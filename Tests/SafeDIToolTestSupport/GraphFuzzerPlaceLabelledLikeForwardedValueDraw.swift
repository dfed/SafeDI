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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type whose place carries the label of a value that a
/// library type it opens is forwarded, the shape of a fault where the place started before the siblings that its fill
/// receives, and got `nil` for them.
///
/// `Core`’s seam `Panel` forwards `token` and has the place `plug`. `Home`’s seam `House` opens `Panel`s, builds a `Logger`,
/// and has a place that `App`’s `RealToken` fills, which receives the `Logger`. Every type’s name starts with `S<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the fill of `House`’s place holds the `Logger` that this house built, and whether a panel of
/// the house opens what the app fills. Where `Garage` stands beside `House`, or the root holds a second `House`, both are read
/// there too.
///
/// The axes of the shape matrix the draw draws:
/// - Whose property is labelled like the forwarded value: drawn (`Labelled`), the place, a property that builds a type with the
///   place, or none.
/// - Whether `App`’s root builds `House` or a third library’s type opens it: drawn (`isOpenedByStreet`).
/// - Two parents: drawn. `Panel` is opened by `House` and by `Garage`, a library type with the same properties in the reverse
///   order (`isPanelOpenedByGarage`), and `House` by `Street` and by the root (`isHouseHeldByRootToo`), in some seeds both.
/// - The `Sendable` and the plain form of the builder of `Panel` and of the place `plug`: drawn, each of the four pairs.
/// - Declaration order: drawn, each of the six orders of `House`’s three properties.
/// - How the fill reads the `Logger`: drawn, required or only if available.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A loop: `GraphFuzzerLaterRoundValueDraw` draws a forwarded value in one.
/// - Two values forwarded: SafeDI looks each label up apart.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerPlaceLabelledLikeForwardedValueDrawTests`), with its
/// other tests in less than 40 s of processor time in a debug build.
enum GraphFuzzerPlaceLabelledLikeForwardedValueDraw {
	/// "LikeForw" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C696B65466F7277

	/// Which property of `House` is labelled like the value that `Panel` is forwarded.
	enum Labelled: CaseIterable, Equatable {
		case place
		case propertyThatLeadsToPlace
		case none
	}

	/// One of `House`’s properties.
	enum HouseProperty: CaseIterable, Equatable {
		case panelBuilder
		case place
		case logger
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let labelled: Labelled
		/// Whether `Street`, a third library’s type, opens `House`, in place of the app’s root.
		let isOpenedByStreet: Bool
		let panelBuilderIsSendable: Bool
		let plugBuilderIsSendable: Bool
		let readIsOnlyIfAvailable: Bool
		/// `House`’s properties in the order it declares them.
		let order: [HouseProperty]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Garage`, a library type that the root holds, has `House`’s properties in the reverse order, so that `Panel`
		/// has two parents.
		let isPanelOpenedByGarage: Bool
		/// Whether the root holds a `House` beside `Street`, so that `House` has two parents. Never where only the root opens it.
		let isHouseHeldByRootToo: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let labelled = random.element(of: [Labelled.place, .place, .propertyThatLeadsToPlace, .propertyThatLeadsToPlace, .none])
		let isOpenedByStreet = random.percentChance(50)
		return Draw(
			seed: seed,
			labelled: labelled,
			isOpenedByStreet: isOpenedByStreet,
			panelBuilderIsSendable: random.percentChance(50),
			plugBuilderIsSendable: random.percentChance(70),
			readIsOnlyIfAvailable: random.percentChance(50),
			order: random.element(of: [
				[.panelBuilder, .place, .logger],
				[.panelBuilder, .logger, .place],
				[.place, .panelBuilder, .logger],
				[.place, .logger, .panelBuilder],
				[.logger, .panelBuilder, .place],
				[.logger, .place, .panelBuilder],
			]),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			isPanelOpenedByGarage: random.percentChance(50),
			isHouseHeldByRootToo: random.percentChance(50) && isOpenedByStreet,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place labelled like a forwarded value seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Core`, `Home`, `Streets` where it opens `House`, and `App`, each above those before it and in a
	/// package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String, fulfilledByType fulfillingType: String? = nil) -> Member {
			Member(attribute: "@Instantiated\(fulfillingType.map { "(fulfilledByType: \"\(prefix)\($0)\")" } ?? "")", label: label, type: type)
		}
		let logger = draw.readIsOnlyIfAvailable
			? (built: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "logger", type: "\(prefix)Logger?"), received: Member(attribute: "@Received(onlyIfAvailable: true)", label: "logger", type: "\(prefix)Logger?"))
			: (built: instantiated("logger", "\(prefix)Logger"), received: Member(attribute: "@Received", label: "logger", type: "\(prefix)Logger"))
		let place: Member = switch draw.labelled {
		case .place:
			instantiated("token", "any \(prefix)Token")
		case .propertyThatLeadsToPlace:
			instantiated("token", "\(prefix)Holder")
		case .none:
			instantiated("ticket", "any \(prefix)Token")
		}
		let houseMembers = draw.order.map { property in
			switch property {
			case .panelBuilder:
				instantiated("panelBuilder", "\(draw.panelBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Panel>")
			case .place:
				place
			case .logger:
				logger.built
			}
		}
		let core = [
			"import SafeDI\n",
			"public protocol \(prefix)Plug: Sendable {}\n",
			declaration(
				of: "\(prefix)Panel",
				macro: "@Instantiable(generateDependencyTree: true)",
				members: [
					Member(attribute: "@Forwarded", label: "token", type: "String"),
					instantiated("plugBuilder", "\(draw.plugBuilderIsSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)Plug>", fulfilledByType: "RealPlug"),
				],
			),
		]
		let home = [
			"import Core\nimport SafeDI\n",
			"public protocol \(prefix)Token: Sendable {}\n",
			declaration(of: "\(prefix)Logger"),
			draw.labelled == .propertyThatLeadsToPlace ? declaration(of: "\(prefix)Holder", members: [instantiated("badge", "any \(prefix)Token")]) : "",
			declaration(of: "\(prefix)House", macro: "@Instantiable(generateDependencyTree: true)", members: houseMembers),
			draw.isPanelOpenedByGarage ? declaration(of: "\(prefix)Garage", macro: "@Instantiable(generateDependencyTree: true)", members: houseMembers.reversed()) : "",
		]
		let streets = [
			"import Core\nimport Home\nimport SafeDI\n",
			declaration(of: "\(prefix)Street", macro: "@Instantiable(generateDependencyTree: true)", members: [instantiated("houseBuilder", "Instantiator<\(prefix)House>")]),
		]
		let rootMembers = (draw.isOpenedByStreet ? [instantiated("street", "\(prefix)Street")] : [])
			+ (!draw.isOpenedByStreet || draw.isHouseHeldByRootToo ? [instantiated("house", "\(prefix)House")] : [])
			+ (draw.isPanelOpenedByGarage ? [instantiated("garage", "\(prefix)Garage")] : [])
		let app = [
			"import Core\nimport Home\nimport SafeDI\n\(draw.isOpenedByStreet ? "import Streets\n" : "")",
			declaration(of: "\(prefix)RealPlug", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Plug).self])", conformances: ", \(prefix)Plug"),
			declaration(of: "\(prefix)RealToken", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Token).self])", conformances: ", \(prefix)Token", members: [logger.received]),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: rootMembers),
		]
		let modules = [("Core", core), ("Home", home)] + (draw.isOpenedByStreet ? [("Streets", streets)] : []) + [("App", app)]
		return modules.enumerated().map { index, module in
			ModuleFixture(
				name: module.0,
				packageName: "\(module.0.lowercased())package",
				swiftFileContentByFilePath: ["\(module.0).swift": module.1.joined(separator: "\n")],
				dependencies: modules.prefix(index).map(\.0),
			)
		}
	}

	/// The probes of `draw`’s graph, at each `House` and at `Garage`: whether the fill of its place holds its own logger, and
	/// whether a panel it opens opens what the app fills.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let token = switch draw.labelled {
		case .place:
			"home.token"
		case .propertyThatLeadsToPlace:
			"home.token.badge"
		case .none:
			"home.ticket"
		}
		let homes = (draw.isOpenedByStreet ? [(name: "street’s house", expression: "street.houseBuilder.instantiate()")] : [])
			+ (!draw.isOpenedByStreet || draw.isHouseHeldByRootToo ? [(name: "root’s house", expression: "house")] : [])
			+ (draw.isPanelOpenedByGarage ? [(name: "garage", expression: "garage")] : [])
		return homes.flatMap { home in
			[
				GraphFuzzerTemplateDraw.ProbePath(
					name: "the logger of the fill in the \(home.name)",
					expression: "{ (root: \(prefix)Root) -> String in let home = root.\(home.expression); let logger: \(prefix)Logger? = home.logger; return logger != nil && (\(token) as! \(prefix)RealToken).logger === logger ? \"its own\" : \"another or none\" }(\(prefix)Root())",
					expected: "its own",
				),
				GraphFuzzerTemplateDraw.ProbePath(
					name: "the plug of a panel of the \(home.name)",
					expression: "{ (root: \(prefix)Root) -> String in let home = root.\(home.expression); return home.panelBuilder.instantiate(\"token\").plugBuilder.instantiate() is \(prefix)RealPlug ? \"the app’s\" : \"another\" }(\(prefix)Root())",
					expected: "the app’s",
				),
			]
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
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
