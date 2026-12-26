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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type with two places, whose fills build one type that reads
/// the label of the first: the shape of a fault in mocks, where that type's read counted for both places alike. Beneath the
/// first place the label is still being built, so the read holds nothing; beneath the second it holds what fills the first.
/// The mock didn't compile, or handed `Root`'s own value of the label to both.
///
/// `Page`, in `Library`, has a dependency tree of its own and two places the app fills: `logger` and `route`. `Root` and
/// `MockRoot`, in `App`, declare `logger` and `spare`, both a `Logger`, and hold `Page`. What fills either place builds `Inner`,
/// which reads `logger` and `spare`. In half the graphs both places are a `Logger`, so that one type fills them; otherwise
/// `PageRoute` fills `route`, and it can open `Page` again. In half the graphs `RootLogger`, which the root builds as its
/// `logger`, reads the library type that the root holds. Only the libraries can call their types' initializers, so the mock calls
/// their public mocks. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one
/// batch.
///
/// The axes of the shape matrix the draw draws:
/// - The first place's form (by value, only if available, lazy): drawn.
/// - What holds the reader in each fill (by value, in either builder, lazily): drawn, for each fill apart.
/// - One type or two for the places: drawn.
/// - `Page` in a loop through the second place, opened by either builder, and without a loop: drawn.
/// - A library between `Library` and `App`: drawn, with a place of the same label as `Page`'s in half the graphs that have one.
/// - A production tree and a mock: every graph has both, judged by the same probes.
/// - Declaration order: drawn, each type's properties as listed or reversed, except `Page`'s.
/// - Integrations: both are drawn.
/// - A type under two parents: `Inner`, in every graph.
///
/// Cells not drawn, each with its reason:
/// - `Page` with `route` declared first: a documented error, since `logger` isn't built yet when the read beneath `route` needs it.
/// - A read that is required: the graph is refused, since the place still being built can't give it.
/// - A loop through the first place, or through both: `GraphFuzzerPlaceBeingBuiltDraw` has one reader for one place in a loop, and
///   one type at both places that opens `Page` again builds without end where a place is held by value.
/// - A place that is a builder, read by its own type: a documented error.
/// - `Root` without the labels: the read finds nothing with the fault too.
/// - Other spellings of the received type: `GraphFuzzerSpellingDraw` writes a property in every spelling at every place.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlacesSharingReaderDraw {
	/// "PlcShare" in ASCII.
	static let randomSeedMask: UInt64 = 0x506C_6353_6861_7265

	/// How `Page` declares the place `logger`.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
	}

	/// What holds `Inner` in a type that fills a place.
	enum Holding: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy

		/// The way from the filling type to its `Inner`.
		var step: String {
			switch self {
			case .value: "inner"
			case .instantiator, .sendableInstantiator: "innerBuilder.instantiate()"
			case .lazy: "lazyInner.instance"
			}
		}
	}

	/// How `PageRoute` opens `Page` again.
	enum Loop: CaseIterable, Equatable {
		case absent
		case instantiator
		case sendableInstantiator
	}

	/// What fills the place `route`.
	enum SecondPlace: Equatable {
		/// `PageLogger`, which fills the place `logger` too.
		case sameType
		/// `PageRoute`.
		case typeOfItsOwn(Holding, Loop)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let placeForm: PlaceForm
		let holding: Holding
		let secondPlace: SecondPlace
		let hasLibraryBetween: Bool
		/// Whether the library type between has the place `logger` too, which `PageLogger` fills as well.
		let libraryBetweenHasThePlace: Bool
		let otherPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Root`'s own `logger` reads the library type that `Root` holds.
		let rootLoggerReadsLibraryType: Bool

		/// Whether what fills the second place holds a `SendableInstantiator`. A lazy `logger` that it captures has to be `Sendable`
		/// then.
		var secondPlacesTypeHasSendableBuilder: Bool {
			switch secondPlace {
			case .sameType: holding == .sendableInstantiator
			case let .typeOfItsOwn(holding, loop): holding == .sendableInstantiator || loop == .sendableInstantiator
			}
		}

		/// How `PageRoute` opens `Page` again.
		var loop: Loop {
			switch secondPlace {
			case .sameType: .absent
			case let .typeOfItsOwn(_, loop): loop
			}
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let hasLibraryBetween = random.percentChance(50)
		return Draw(
			seed: seed,
			placeForm: random.element(of: PlaceForm.allCases),
			holding: random.element(of: Holding.allCases),
			secondPlace: random.percentChance(30) ? .sameType : .typeOfItsOwn(random.element(of: Holding.allCases), random.element(of: Loop.allCases)),
			hasLibraryBetween: hasLibraryBetween,
			libraryBetweenHasThePlace: random.percentChance(50) && hasLibraryBetween,
			otherPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			rootLoggerReadsLibraryType: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "places sharing a reader seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let logger = "any \(prefix)Logger"
		func declaration(of type: String, macro: String = "@Instantiable", conformingTo conformance: String? = nil, isReversed: Bool = draw.otherPropertiesAreReversed, initializerAccess: String = "public ", _ members: [Member]) -> String {
			self.declaration(of: "\(prefix)\(type)", macro: macro, conformance: conformance.map { "\(prefix)\($0)" }, initializerAccess: initializerAccess, members: isReversed ? members.reversed() : members)
		}
		func inner(heldAs holding: Holding) -> Member {
			switch holding {
			case .value: Member(attribute: "@Instantiated", label: "inner", type: "\(prefix)Inner")
			case .instantiator: Member(attribute: "@Instantiated", label: "innerBuilder", type: "Instantiator<\(prefix)Inner>")
			case .sendableInstantiator: Member(attribute: "@Instantiated", label: "innerBuilder", type: "SendableInstantiator<\(prefix)Inner>")
			case .lazy: Member(attribute: "@Instantiated", label: "lazyInner", type: "LazilyInstantiated<\(prefix)Inner>")
			}
		}
		let loggerPlace = switch draw.placeForm {
		case .value:
			Member(attribute: "@Instantiated", label: "logger", type: logger)
		case .onlyIfAvailable:
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "logger", type: "(\(logger))?")
		case .lazy:
			Member(attribute: "@Instantiated", label: "logger", type: "\(draw.secondPlacesTypeHasSendableBuilder ? "Sendable" : "")LazilyInstantiated<\(logger)>")
		}
		let secondPlacesType = switch draw.secondPlace {
		case .sameType: logger
		case .typeOfItsOwn: "any \(prefix)Route"
		}
		let libraryTypesMacro = "@Instantiable(generateDependencyTree: true, generateMock: .public)"
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Logger: Sendable {}\n",
			"public protocol \(prefix)Route: Sendable {}\n",
			declaration(of: "Page", macro: libraryTypesMacro, isReversed: false, initializerAccess: "", [loggerPlace, Member(attribute: "@Instantiated", label: "route", type: secondPlacesType)]),
		]
		let page = Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")
		let middle = ["import Library\nimport SafeDI\n", declaration(of: "Shell", macro: libraryTypesMacro, initializerAccess: "", draw.libraryBetweenHasThePlace ? [page, loggerPlace] : [page])]
		let heldByRoot = draw.hasLibraryBetween ? Member(attribute: "@Instantiated", label: "shell", type: "\(prefix)Shell") : page
		let rootsMembers = [
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)RootLogger\")", label: "logger", type: logger),
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)SpareLogger\")", label: "spare", type: logger),
			heldByRoot,
		]
		var app = [
			"\(draw.hasLibraryBetween ? "import Middle\n" : "")import Library\nimport SafeDI\n",
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", rootsMembers),
			declaration(of: "MockRoot", macro: "@Instantiable(generateMock: true)", rootsMembers),
			declaration(of: "RootLogger", conformingTo: "Logger", draw.rootLoggerReadsLibraryType
				? [Member(attribute: "@Received(onlyIfAvailable: true)", label: heldByRoot.label, type: "\(heldByRoot.type)?")]
				: []),
			declaration(of: "SpareLogger", conformingTo: "Logger", []),
			declaration(of: "PageLogger", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Logger.self])", conformingTo: "Logger", [inner(heldAs: draw.holding)]),
			declaration(of: "Inner", [
				Member(attribute: "@Received(onlyIfAvailable: true)", label: "logger", type: "(\(logger))?"),
				Member(attribute: "@Received(onlyIfAvailable: true)", label: "spare", type: "(\(logger))?"),
			]),
		]
		switch draw.secondPlace {
		case .sameType:
			break
		case let .typeOfItsOwn(holding, loop):
			let opensPage = switch loop {
			case .absent:
				[Member]()
			case .instantiator:
				[Member(attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>")]
			case .sendableInstantiator:
				[Member(attribute: "@Instantiated", label: "pageBuilder", type: "SendableInstantiator<\(prefix)Page>")]
			}
			app.append(declaration(of: "PageRoute", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Route.self])", conformingTo: "Route", [inner(heldAs: holding)] + opensPage))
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

	/// The probes of `draw`'s graph, for `Root` and for the mock of `MockRoot`: what the two reads hold beneath each place in each
	/// round of `Page` and in what fills the place of the library type between, and whether `RootLogger` holds the library type
	/// that the root does, where it reads it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let place = switch draw.placeForm {
		case .value, .onlyIfAvailable:
			"logger"
		case .lazy:
			"logger.instance"
		}
		let (secondFill, secondHolding) = switch draw.secondPlace {
		case .sameType: ("PageLogger", draw.holding)
		case let .typeOfItsOwn(holding, _): ("PageRoute", holding)
		}
		return [("Root", "\(prefix)Root()"), ("the mock", "\(prefix)MockRoot.mock()")].flatMap { rootName, root in
			let heldByRoot = draw.hasLibraryBetween ? "shell" : "page"
			let page = draw.hasLibraryBetween ? "root.shell.page" : "root.page"
			let pages = [("first round", page)]
				+ (draw.loop == .absent ? [] : [("second round", "(\(page).route as! \(prefix)PageRoute).pageBuilder.instantiate()")])
			let beneathFirst = "(holder.\(place) as! \(prefix)PageLogger).\(draw.holding.step)"
			let beneathSecond = "(holder.route as! \(prefix)\(secondFill)).\(secondHolding.step)"
			let readers = pages.flatMap { [("\($0.0), first place", $0.1, beneathFirst, "nil"), ("\($0.0), second place", $0.1, beneathSecond, "\(prefix)PageLogger")] }
				+ (draw.libraryBetweenHasThePlace ? [("library between", "root.shell", beneathFirst, "nil")] : [])
			let reads = readers.map { name, holder, reader, expected in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(rootName), \(name)",
					expression: "{ () -> String in let root = \(root); let holder = \(holder); let reader = \(reader); return withExtendedLifetime((root, holder)) { [reader.logger, reader.spare].map { (logger: (any \(prefix)Logger)?) in logger.map { String(describing: type(of: $0)) } ?? \"nil\" }.joined(separator: \" \") } }()",
					expected: "\(expected) \(prefix)SpareLogger",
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
