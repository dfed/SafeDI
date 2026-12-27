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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a `mockOnly` declaration, a fake, beside the production
/// declaration of a type both fulfill, the shape of the fix that keeps `mockOnly` types out of production code: a module
/// that generates a `generateDependencyTree` type gave the fake a scope too, so the fake could take the place of the
/// production type, by whichever name came first alphabetically, and production code could build the production type through
/// a `mockOnly` extension of it, which has no `instantiate()`.
///
/// `Contract` is a protocol, `Production` the class that production code builds for it and `Fake` the `mockOnly`
/// declaration (`FakeForm`). The three are named `First`, `Second` and `Third` in each of the six orders (`NameOrder`).
/// `Screen` (`generateDependencyTree: true`) and `Root` (`isRoot: true`), which builds `Screen`, each declare `item`, the
/// property the two could fulfill, in one of twelve forms (`ItemForm`, `itemForms(besides:)`), themselves or through a
/// `Holder` they build by value, whose name comes before or after the three (`HolderPlace`). `Contract` and `Production`
/// live in the feature module; `Fake`, `Holder` and `Screen` live there or beside `Root` in the app module. Every type's name starts with
/// `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: the name of the type of the instance `item` holds or builds, under `Root` and under `Root`'s
/// `Screen`, which is `Production`'s in every graph, as the Manual says a `mockOnly` declaration contributes no production
/// instantiation path. Release 2.4.5 is no reference here: it builds the fake in some of these graphs, and builds what
/// this draw reads once the fake is deleted from them.
///
/// The axes of the shape matrix the draw draws:
/// - Name order: drawn, all six orders of the three names, and the name of the type that declares `item` before or after
///   them.
/// - Declaration order: drawn (`fakeIsDeclaredFirst`), where the fake and the production type share a file. `item` is the
///   only property that names either, so the order of properties decides nothing about it.
/// - Integrations: both are drawn, `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and
///   `.swiftPackagePlugin` in the rest.
/// - Module boundary: drawn for the fake, for the type that declares `item` and for the seam.
/// - The top: a root and a seam are drawn, in one module and in two.
/// - A type reached under two parents: drawn. `Production`, and `Holder` where it is drawn, are built beneath `Root` and
///   beneath `Screen`.
/// - The wrapper of `item`: drawn, by value and in all six wrappers.
/// - Spellings of the property's type: `any Contract`, `(any Contract)?` and `Production` are drawn, with
///   `fulfilledByType:` naming either.
/// - The fixed shape's neighbouring cases: the graphs whose `Screen` cannot see the fake, which were right without the
///   fix, are drawn beside the rest (`isTheFixShape`), as are the name orders that were.
///
/// Cells not drawn. `SafeDIToolGraphFuzzerMockOnlyFakeDrawTests.outcomes_pass_inTheCellsTheDrawLeavesOut` judges the first
/// four, with the fake's name before the other types' and after them:
/// - A position inside a fill: each drawn seam sees `Production`, so it takes no builder. The test puts `Production` in the
///   app module and the fake in the feature module, so that the seam takes a builder, which `Root` fills.
/// - `(any Contract)?` built only if available where only the fake fulfills it: `nil` in production.
/// - `Production?` built only if available, and `erasedToConcreteExistential: true`, beside a fake that subclasses
///   `Production`.
/// - A `Production` that is nested, and one that is generic, beside such a fake.
/// - A required property only the fake fulfills: the seam takes a builder, which
///   `SafeDIToolProductionMockOnlyFulfillerTests.generate_takesBuilderForProtocol_whenOnlyFakeFulfillsIt` pins, and a
///   root cannot fill it, which `…generate_reportsTypeWithoutProductionDeclaration_whenRootCallsScreenAndOnlyFakeFulfillsProtocol`
///   pins; a graph the tool rejects has no value to judge.
/// - The type's own property versus the tree's: no type receives `item`; the fix chooses the declaration an
///   `@Instantiated` property builds, never a provider.
/// - Other spellings of the property's type: the tool finds a declaration by the type a property is built as, so
///   another spelling of it (a typealias) is another type, which nothing here fulfills.
/// - Mocks: the shape declares no `generateMock`. A mock builds the fake, from a table of its own the fix does not touch,
///   which `…generate_buildsProductionTypeInTreeAndFakeInMock_whenOwnerGeneratesBoth` pins beside the same tree's
///   production code.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 120 seeds (`SafeDIToolGraphFuzzerMockOnlyFakeDrawTests`), with its other tests
/// about 50 s of processor time in a debug build.
enum GraphFuzzerMockOnlyFakeDraw {
	/// "MockFake" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D6F636B46616B65

	/// Which of the three types’ names comes first, second and third alphabetically.
	enum NameOrder: CaseIterable, Equatable {
		case contractProductionFake
		case contractFakeProduction
		case productionContractFake
		case productionFakeContract
		case fakeContractProduction
		case fakeProductionContract

		/// The names, without the graph's prefix.
		var names: (contract: String, production: String, fake: String) {
			switch self {
			case .contractProductionFake:
				(contract: "First", production: "Second", fake: "Third")
			case .contractFakeProduction:
				(contract: "First", production: "Third", fake: "Second")
			case .productionContractFake:
				(contract: "Second", production: "First", fake: "Third")
			case .productionFakeContract:
				(contract: "Third", production: "First", fake: "Second")
			case .fakeContractProduction:
				(contract: "Second", production: "Third", fake: "First")
			case .fakeProductionContract:
				(contract: "Third", production: "Second", fake: "First")
			}
		}
	}

	/// What the `mockOnly` declaration is, and what it lists in `fulfillingAdditionalTypes`.
	enum FakeForm: CaseIterable, Equatable {
		/// A class of its own that lists `Contract`.
		case fulfillsContract
		/// A subclass of `Production` that lists `Production`.
		case subclassesProduction
		/// A subclass of `Production` that lists `Production` and `Contract`.
		case subclassesProductionAndFulfillsContract
		/// An extension of `Production` that lists `Contract`, which `Production`'s own declaration does not.
		case extendsProduction
	}

	/// How `item` is declared.
	enum ItemForm: CaseIterable, Equatable {
		case contract
		case contractOnlyIfAvailable
		case contractFulfilledByProduction
		case production
		case instantiator
		case sendableInstantiator
		case erasedInstantiatorOfContract
		case erasedInstantiatorOfProduction
		case sendableErasedInstantiatorOfContract
		case sendableErasedInstantiatorOfProduction
		case lazy
		case sendableLazy

		/// Whether the property is built as `Contract`, which a declaration that lists `Contract` fulfills, rather than as
		/// `Production`.
		var isBuiltAsContract: Bool {
			switch self {
			case .contract, .contractOnlyIfAvailable, .erasedInstantiatorOfContract, .sendableErasedInstantiatorOfContract:
				true
			case .contractFulfilledByProduction, .production, .instantiator, .sendableInstantiator, .erasedInstantiatorOfProduction, .sendableErasedInstantiatorOfProduction, .lazy, .sendableLazy:
				false
			}
		}
	}

	/// Which type declares `item`: `Root` and `Screen` themselves, or the `Holder` each builds.
	enum HolderPlace: CaseIterable, Equatable {
		case none
		/// A `Holder` whose name comes before the three types’ names.
		case namedFirst
		/// A `Holder` whose name comes after them.
		case namedLast
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let nameOrder: NameOrder
		let fakeForm: FakeForm
		let itemForm: ItemForm
		let holderPlace: HolderPlace
		/// Whether `Screen`, and `Holder` with it, live in the feature module rather than beside `Root`.
		let screenIsInFeatureModule: Bool
		/// Whether `Fake` lives in the feature module, beside `Production`, rather than in the app module.
		let fakeIsInFeatureModule: Bool
		/// Whether the fake is declared before the production type, where one file holds both.
		let fakeIsDeclaredFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The names of the three types.
		var names: (contract: String, production: String, fake: String) {
			let names = nameOrder.names
			return (contract: typePrefix + names.contract, production: typePrefix + names.production, fake: typePrefix + names.fake)
		}

		/// The name of `Holder`, or `nil` where `Root` and `Screen` declare `item` themselves.
		var holderName: String? {
			switch holderPlace {
			case .none:
				nil
			case .namedFirst:
				typePrefix + "Card"
			case .namedLast:
				typePrefix + "Wrapper"
			}
		}

		/// Whether this is the shape of the fix: the module that generates `Screen` sees the fake. With the fix reverted, the
		/// names decide which of these graphs fail.
		var isTheFixShape: Bool {
			fakeIsInFeatureModule || !screenIsInFeatureModule
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let nameOrder = random.element(of: NameOrder.allCases)
		let fakeForm = random.element(of: FakeForm.allCases)
		return Draw(
			seed: seed,
			nameOrder: nameOrder,
			fakeForm: fakeForm,
			itemForm: random.element(of: itemForms(besides: fakeForm)),
			holderPlace: random.element(of: HolderPlace.allCases),
			screenIsInFeatureModule: random.percentChance(50),
			fakeIsInFeatureModule: random.percentChance(70),
			fakeIsDeclaredFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The forms `item` is drawn in beside a fake of `fakeForm`.
	static func itemForms(besides fakeForm: FakeForm) -> [ItemForm] {
		switch fakeForm {
		case .fulfillsContract:
			// The fake lists `Contract` alone, so it could take the place of nothing built as `Production`; the one such form
			// drawn is the one whose type is still `Contract`.
			ItemForm.allCases.filter { $0.isBuiltAsContract || $0 == .contractFulfilledByProduction }
		case .subclassesProduction, .subclassesProductionAndFulfillsContract:
			ItemForm.allCases
		case .extendsProduction:
			// Nothing in production fulfills `Contract` where only the extension lists it.
			ItemForm.allCases.filter { !$0.isBuiltAsContract }
		}
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "mockOnly fake seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let names = draw.names
		let productionLists = draw.fakeForm == .extendsProduction ? "" : "(fulfillingAdditionalTypes: [\(names.contract).self])"
		let production = """
		@Instantiable\(productionLists)
		open class \(names.production): Instantiable, \(names.contract), @unchecked Sendable {
		    public init() {}
		}

		"""
		let fake = fakeDeclaration(of: draw)
		var feature = ["import SafeDI\n", "public protocol \(names.contract): AnyObject, Sendable {}\n"]
		var app = ["import Feature\nimport SafeDI\n"]
		if draw.fakeIsInFeatureModule {
			feature += draw.fakeIsDeclaredFirst ? [fake, production] : [production, fake]
		} else {
			feature.append(production)
			app.append(fake)
		}
		// `Root` and `Screen` hold `Holder` or, without one, `item` itself.
		let item = itemDeclaration(of: draw)
		let held = draw.holderName.map { (attribute: "@Instantiated", label: "holder", type: $0) } ?? item
		let holder = draw.holderName.map { [declaration(of: $0, attribute: "@Instantiable", properties: [item])] } ?? []
		let screen = holder + [declaration(of: draw.typePrefix + "Screen", attribute: "@Instantiable(generateDependencyTree: true)", properties: [held])]
		if draw.screenIsInFeatureModule {
			feature += screen
		} else {
			app += screen
		}
		app.append(declaration(of: draw.typePrefix + "Root", attribute: "@Instantiable(isRoot: true)", properties: [held, (attribute: "@Instantiated", label: "screen", type: draw.typePrefix + "Screen")]))
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: the type of the instance `item` holds or builds, under `Root` and under its `Screen`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let step = switch draw.itemForm {
		case .contract, .contractOnlyIfAvailable, .contractFulfilledByProduction, .production:
			""
		case .instantiator, .sendableInstantiator, .erasedInstantiatorOfContract, .erasedInstantiatorOfProduction, .sendableErasedInstantiatorOfContract, .sendableErasedInstantiatorOfProduction:
			".instantiate()"
		case .lazy, .sendableLazy:
			".instance"
		}
		return ["", ".screen"].map { top in
			let read = "\(draw.typePrefix)Root()\(top)\(draw.holderName == nil ? "" : ".holder").item\(step)"
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "Root\(top) item",
				expression: draw.itemForm == .contractOnlyIfAvailable
					? "\(read).map { String(describing: type(of: $0)) } ?? \"nil\""
					: "String(describing: type(of: \(read)))",
				expected: draw.names.production,
			)
		}
	}

	private static func fakeDeclaration(of draw: Draw) -> String {
		let names = draw.names
		switch draw.fakeForm {
		case .fulfillsContract:
			return """
			@Instantiable(fulfillingAdditionalTypes: [\(names.contract).self], mockOnly: true)
			public final class \(names.fake): \(names.contract) {
			    public init() {}
			    public static func mock() -> \(names.fake) { \(names.fake)() }
			}

			"""
		case .subclassesProduction, .subclassesProductionAndFulfillsContract:
			let listed = draw.fakeForm == .subclassesProduction ? [names.production] : [names.production, names.contract]
			return """
			@Instantiable(fulfillingAdditionalTypes: [\(listed.map { $0 + ".self" }.joined(separator: ", "))], mockOnly: true)
			public final class \(names.fake): \(names.production), @unchecked Sendable {
			    public override init() { super.init() }
			    public static func mock() -> \(names.fake) { \(names.fake)() }
			}

			"""
		case .extendsProduction:
			return """
			@Instantiable(fulfillingAdditionalTypes: [\(names.contract).self], mockOnly: true)
			extension \(names.production) {
			    public static func mock() -> \(names.production) { \(names.production)() }
			}

			"""
		}
	}

	private static func itemDeclaration(of draw: Draw) -> (attribute: String, label: String, type: String) {
		let names = draw.names
		let (attribute, type) = switch draw.itemForm {
		case .contract:
			("@Instantiated", "any \(names.contract)")
		case .contractOnlyIfAvailable:
			("@Instantiated(onlyIfAvailable: true)", "(any \(names.contract))?")
		case .contractFulfilledByProduction:
			("@Instantiated(fulfilledByType: \"\(names.production)\")", "any \(names.contract)")
		case .production:
			("@Instantiated", names.production)
		case .instantiator:
			("@Instantiated", "Instantiator<\(names.production)>")
		case .sendableInstantiator:
			("@Instantiated", "SendableInstantiator<\(names.production)>")
		case .erasedInstantiatorOfContract:
			("@Instantiated(fulfilledByType: \"\(names.contract)\")", "ErasedInstantiator<(), any \(names.contract)>")
		case .erasedInstantiatorOfProduction:
			("@Instantiated(fulfilledByType: \"\(names.production)\")", "ErasedInstantiator<(), any \(names.contract)>")
		case .sendableErasedInstantiatorOfContract:
			("@Instantiated(fulfilledByType: \"\(names.contract)\")", "SendableErasedInstantiator<(), any \(names.contract)>")
		case .sendableErasedInstantiatorOfProduction:
			("@Instantiated(fulfilledByType: \"\(names.production)\")", "SendableErasedInstantiator<(), any \(names.contract)>")
		case .lazy:
			("@Instantiated", "LazilyInstantiated<\(names.production)>")
		case .sendableLazy:
			("@Instantiated", "SendableLazilyInstantiated<\(names.production)>")
		}
		return (attribute: attribute, label: "item", type: type)
	}

	private static func declaration(of type: String, attribute: String, properties: [(attribute: String, label: String, type: String)]) -> String {
		"""
		\(attribute)
		public final class \(type): Instantiable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
