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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a type that takes a value only if available as a double optional:
/// `@Received(onlyIfAvailable: true) let db: Db??`. Such a receive takes what gives a `Db?`, so a `Db` too.
///
/// `Kit` declares `Store` and `Db`. `Panel` takes the `db`, as a type of `Kit` or of the app, and `Row` may stand beside it, which
/// needs the `db`. `Hall` holds both, `Panel` by value, lazily or by a builder, or on a `Shelf` that the library builds. Every
/// type’s name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// `Hall` may also hold an `Atlas` and a `Lamp` that read each other. Only one of them can get the other (`Siblings`).
///
/// What the probe reads: whether `Panel` and `Row` hold the `db` that the app makes, or that the test forwards, and which of
/// the `Atlas` and the `Lamp` holds the other.
///
/// The axes of the shape matrix the draw draws:
/// - The spelling of `Panel`’s property: drawn, `Db??`, `(Db?)?`, or the neighbor `Db?`. Each also of `any Store`.
/// - What gives the `db`: drawn. The app’s root makes it above `Hall`, or `Hall` makes it, each as a value or a
///   `LazilyInstantiated`, or `Hall` is forwarded a `Db`, a `Db?` or a `Db??`. Or `Hall` is a library type and the `db` is its place,
///   a `Db?` that the app fills.
/// - Whether `Panel` takes the `db` under another name: drawn.
/// - Declaration order: drawn, `Hall` declares `Panel` before or after the value, and `Row` between them or at the end.
/// - How `Hall` holds `Panel`: drawn.
/// - Who builds `Panel`: drawn, the app, or the library (`generateDependencyTree: true`).
/// - Whether `Panel` stands on a `Shelf`, a library’s type with its own tree, which takes the `db` for it: drawn.
/// - Who builds a `Hall` that is forwarded the `db`: drawn, the app or the library.
/// - Siblings that read each other, one or both as a double optional: drawn, in both orders.
/// - Whether a `Guest` beside `Hall`, which holds no `Panel`, is forwarded a `Db??` of the same name: drawn. What `Panel` gets doesn’t
///   change with it.
/// - Whether a mock builds the types: drawn, `.mock()` of the type that makes the `db`.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - `Optional<Db?>`: the macro stops a receive only if available that isn’t spelled with `?`.
/// - A `Panel` beneath a `Guest` too: SafeDI stops a type that takes the `Db??` of one parent and the `Db` of another.
/// - A third `?`: SafeDI takes one layer of a receive only if available, so nothing gives a `Db???` but a `Db??` or itself.
/// - `Db?` beneath a forwarded `Db??`: nothing gives it, on SafeDI 2.4.6 too, as Swift wouldn’t convert it.
/// - A type alias of the double optional: SafeDI compares the names of types as they are written.
/// - Siblings that read each other in a mock or in a library’s type with its own tree: the draws of circles have them.
/// - A `SendableInstantiator` beside a `LazilyInstantiated`: SafeDI stops it with its own error, for a `Db?` too.
/// - A `Shelf`, or a `Panel` with its own tree, in a library’s `Hall` with its own tree that is forwarded the `db`: the steps from one
///   such type to another are the seam draws’ own.
///
/// SafeDI stops some seeds, and `Draw.error` says which and with what.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerDoubleOptionalDraw {
	/// "TwoMarks" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F4D61726B73

	/// How `Panel`’s property spells the type that it takes.
	enum Spelling: CaseIterable, Equatable {
		case single
		case double
		case doubleInParentheses

		func type(of value: String) -> String {
			switch self {
			case .single: "\(value)?"
			case .double: "\(value)??"
			case .doubleInParentheses: "(\(value)?)?"
			}
		}
	}

	/// What gives the `db`.
	enum Source: CaseIterable, Equatable {
		case madeAboveHall
		case madeByHall
		case lazyAboveHall
		case lazyInHall
		case forwarded
		case forwardedOptional
		case forwardedDoubleOptional
		/// The place of a library type, which the app fills.
		case place

		/// The type of the property that gives the `db`.
		func type(of value: String) -> String {
			switch self {
			case .madeAboveHall, .madeByHall, .forwarded: value
			case .lazyAboveHall, .lazyInHall: "LazilyInstantiated<\(value)>"
			case .forwardedOptional, .place: "\(value)?"
			case .forwardedDoubleOptional: "\(value)??"
			}
		}

		var isForwarded: Bool {
			switch self {
			case .madeAboveHall, .madeByHall, .lazyAboveHall, .lazyInHall, .place: false
			case .forwarded, .forwardedOptional, .forwardedDoubleOptional: true
			}
		}

		var isLazy: Bool {
			switch self {
			case .lazyAboveHall, .lazyInHall: true
			case .madeAboveHall, .madeByHall, .forwarded, .forwardedOptional, .forwardedDoubleOptional, .place: false
			}
		}

		/// Whether the app’s root makes the `db`.
		var isAboveHall: Bool {
			switch self {
			case .madeAboveHall, .lazyAboveHall: true
			case .madeByHall, .lazyInHall, .forwarded, .forwardedOptional, .forwardedDoubleOptional, .place: false
			}
		}
	}

	/// How `Hall` holds `Panel`.
	enum Holding: CaseIterable, Equatable {
		case value
		case lazy
		case builder
		case sendableBuilder

		/// The property that holds `type` as `label`, or as what `label` starts.
		func member(_ label: String, of type: String) -> Member {
			switch self {
			case .value: Member(attribute: "@Instantiated", label: label, type: type)
			case .lazy: Member(attribute: "@Instantiated", label: "\(label)Later", type: "LazilyInstantiated<\(type)>")
			case .builder: Member(attribute: "@Instantiated", label: "\(label)Builder", type: "Instantiator<\(type)>")
			case .sendableBuilder: Member(attribute: "@Instantiated", label: "\(label)Builder", type: "SendableInstantiator<\(type)>")
			}
		}

		/// The step from `Hall` to what it holds as `label`.
		func step(to label: String) -> String {
			switch self {
			case .value: label
			case .lazy: "\(label)Later.instance"
			case .builder, .sendableBuilder: "\(label)Builder.instantiate()"
			}
		}
	}

	/// What `Hall` holds besides, an `Atlas` and a `Lamp` that read each other.
	enum Siblings: CaseIterable, Equatable {
		case none
		/// A `Page` inside the `Atlas` takes the `Lamp?`, and the `Lamp` takes the `Atlas??`. The `Page` gets its value,
		/// whichever `Hall` declares first.
		case pageTakesLamp
		/// `Hall` holds an `Atlas?`, which takes the `Lamp??`, and the `Lamp` takes the `Atlas??`. The one that `Hall` declares last
		/// gets its value.
		case hallHoldsOptionalAtlas
	}

	struct Member: Equatable {
		let attribute: String
		let label: String
		let type: String
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let spelling: Spelling
		/// Whether the properties name `any Store`, and not the class.
		let isErased: Bool
		let source: Source
		/// Whether `Panel` takes the `db` under another name.
		let isRenamed: Bool
		let panelHolding: Holding
		/// Whether `Hall` holds a `Row`, which needs the `db`.
		let hasRow: Bool
		let hallDeclaresPanelFirst: Bool
		let hallDeclaresRowLast: Bool
		/// Whether `Kit` declares `Panel`.
		let panelIsInKit: Bool
		/// Whether the library that declares `Panel` builds it.
		let panelHasOwnTree: Bool
		/// Whether `Hall` holds `Panel` on the library’s `Shelf`.
		let panelIsOnShelf: Bool
		/// Whether the library declares `Hall`, which is forwarded the `db`, and builds it.
		let forwardedHallHasOwnTree: Bool
		/// The `Atlas` and the `Lamp`, and whether `Hall` declares the `Lamp` first.
		let siblings: Siblings
		let hallDeclaresLampFirst: Bool
		/// Whether the type that makes the `db` is a mock.
		let isMock: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether the app’s root also holds a `Guest` that is forwarded a `Db??`, which no `Panel` takes.
		let hasGuest: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// The property that gives the `db`, what it gives to a `Row`, and `Panel`’s property, as types of the graph’s names.
		var types: (given: String, value: String, taken: String) {
			let value = isErased ? "any \(typePrefix)Store" : "\(typePrefix)Db"
			// What a `?` or `.self` can follow, as it can’t follow `any Store`.
			let nameOfValue = isErased ? "(\(value))" : value
			let given = source.isLazy ? source.type(of: value) : source.type(of: nameOfValue)
			let property = given == nameOfValue ? value : given
			return (given: property, value: source.isLazy ? value : property, taken: spelling.type(of: nameOfValue))
		}

		/// Whether `Panel` takes a double optional where a plain `db` is given.
		var takesPlainValueAsDoubleOptional: Bool {
			guard spelling != .single else { return false }
			return switch source {
			case .madeAboveHall, .madeByHall, .lazyAboveHall, .lazyInHall, .forwarded: true
			case .forwardedOptional, .forwardedDoubleOptional, .place: false
			}
		}

		/// What SafeDI says of a graph that it stops, and `nil` for one that it builds. It stops a `Db??` that `Hall` is forwarded and
		/// that a library’s type with its own tree takes for what it holds, or under another name: such a type takes a `Db?`, which
		/// Swift doesn’t make of a `Db??`.
		var error: String? {
			guard source == .forwardedDoubleOptional, panelIsOnShelf || panelHasOwnTree && isRenamed else { return nil }
			let taken = Spelling.double.type(of: isErased ? "(any \(typePrefix)Store)" : "\(typePrefix)Db")
			return "SafeDI cannot hand `\(typePrefix)Panel` the `\(isRenamed ? "kept" : "db"): \(taken)` that `\(typePrefix)Hall`, the nearest type above it that makes one, makes: on some way to `\(typePrefix)Panel` through a library type of another module, it would get `nil` instead."
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let source = random.element(of: Source.allCases)
		let panelIsInKit = random.percentChance(60) || source == .place
		let isMock = random.percentChance(30) && !source.isForwarded && source != .place
		let isRenamed = random.percentChance(30)
		let panelHasOwnTree = panelIsInKit && random.percentChance(40)
		let panelIsOnShelf = panelIsInKit && random.percentChance(60)
		let forwardedHallHasOwnTree = source.isForwarded && panelIsInKit && !panelHasOwnTree && !panelIsOnShelf && random.percentChance(70)
		return Draw(
			seed: seed,
			spelling: source == .forwardedDoubleOptional ? random.element(of: [.double, .doubleInParentheses]) : random.element(of: Spelling.allCases),
			isErased: random.percentChance(40) || source == .place,
			source: source,
			isRenamed: isRenamed,
			panelHolding: random.element(of: source.isLazy ? [.value, .lazy, .builder] : Holding.allCases),
			hasRow: random.percentChance(50),
			hallDeclaresPanelFirst: random.percentChance(50),
			hallDeclaresRowLast: random.percentChance(50),
			panelIsInKit: panelIsInKit,
			panelHasOwnTree: panelHasOwnTree,
			panelIsOnShelf: panelIsOnShelf,
			forwardedHallHasOwnTree: forwardedHallHasOwnTree,
			siblings: isMock || forwardedHallHasOwnTree || source == .place ? .none : random.element(of: Siblings.allCases),
			hallDeclaresLampFirst: random.percentChance(50),
			isMock: isMock,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			hasGuest: random.percentChance(40),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "double optional seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let (given, value, taken) = draw.types
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			"""
			\(macro)
			public final class \(prefix)\(type): Instantiable, @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let db = Member(
			attribute: draw.source == .place ? "@Instantiated(onlyIfAvailable: true)" : draw.source.isForwarded ? "@Forwarded" : draw.isErased ? "@Instantiated(fulfilledByType: \"\(prefix)Db\")" : "@Instantiated",
			label: "db",
			type: given,
		)
		let panel = declaration(of: "Panel", macro: draw.panelHasOwnTree ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable", [
			Member(
				attribute: draw.isRenamed ? "@Received(fulfilledByDependencyNamed: \"db\", ofType: \(value.hasPrefix("any ") ? "(\(value))" : value).self, onlyIfAvailable: true)" : "@Received(onlyIfAvailable: true)",
				label: draw.isRenamed ? "kept" : "db",
				type: taken,
			),
		])
		let row = declaration(of: "Row", [Member(attribute: "@Received", label: "db", type: value)])
		let rows = draw.hasRow ? [Member(attribute: "@Instantiated", label: "row", type: "\(prefix)Row")] : []
		let hallMakesValue = !draw.source.isAboveHall
		let values = (hallMakesValue ? [db] : []) + (draw.hallDeclaresRowLast ? [] : rows)
		let shelf = declaration(of: "Shelf", macro: "@Instantiable(generateDependencyTree: true)", [Member(attribute: "@Instantiated", label: "panel", type: "\(prefix)Panel")])
		let panels = [draw.panelIsOnShelf ? draw.panelHolding.member("shelf", of: "\(prefix)Shelf") : draw.panelHolding.member("panel", of: "\(prefix)Panel")]
		func takes(_ label: String, as type: String) -> Member {
			Member(attribute: "@Received(onlyIfAvailable: true)", label: label, type: "\(prefix)\(type)")
		}
		let lamp = Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp")
		let atlasAndLamp = switch draw.siblings {
		case .none: [Member]()
		case .pageTakesLamp: [Member(attribute: "@Instantiated", label: "atlas", type: "\(prefix)Atlas"), lamp]
		case .hallHoldsOptionalAtlas: [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "atlas", type: "\(prefix)Atlas?"), lamp]
		}
		let hallMembers = (draw.hallDeclaresPanelFirst ? panels + values : values + panels) + (draw.hallDeclaresRowLast ? rows : [])
			+ (draw.hallDeclaresLampFirst ? atlasAndLamp.reversed() : atlasAndLamp)
		let libraryHolds = draw.source == .place || draw.forwardedHallHasOwnTree
		let hall = declaration(of: "Hall", macro: libraryHolds ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable", hallMembers)
		let valueClass = """
		@Instantiable(fulfillingAdditionalTypes: [\(prefix)Store.self])
		public final class \(prefix)Db: \(prefix)Store, Instantiable, @unchecked Sendable {
		    public init() {}
		}

		"""
		let root = declaration(of: "Root", macro: draw.isMock ? "@Instantiable(generateMock: .public)" : "@Instantiable(isRoot: true)", (hallMakesValue ? [] : [db]) + [
			draw.source.isForwarded
				? Member(attribute: "@Instantiated", label: "hallBuilder", type: "Instantiator<\(prefix)Hall>")
				: Member(attribute: "@Instantiated", label: "hall", type: "\(prefix)Hall"),
		] + (draw.hasGuest ? [Member(attribute: "@Instantiated", label: "guestBuilder", type: "Instantiator<\(prefix)Guest>")] : []))
		let guests = draw.hasGuest ? [declaration(of: "Guest", [Member(attribute: "@Forwarded", label: "db", type: Spelling.double.type(of: draw.isErased ? "(any \(prefix)Store)" : "\(prefix)Db"))])] : []
		let panelInKit = draw.panelIsInKit ? [panel] + (draw.panelIsOnShelf ? [shelf] : []) : []
		let panelInApp = draw.panelIsInKit ? [] : [panel]
		let siblings = switch draw.siblings {
		case .none: [String]()
		case .pageTakesLamp: [
				declaration(of: "Page", [takes("lamp", as: "Lamp?")]),
				declaration(of: "Atlas", [Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")]),
				declaration(of: "Lamp", [takes("atlas", as: "Atlas??")]),
			]
		case .hallHoldsOptionalAtlas: [
				declaration(of: "Atlas", [takes("lamp", as: "Lamp??")]),
				declaration(of: "Lamp", [takes("atlas", as: "Atlas??")]),
			]
		}
		let halls = (draw.hasRow ? [row] : []) + siblings + [hall]
		let valueIsInKit = draw.source != .place
		let kit = ["import SafeDI\n", "public protocol \(prefix)Store: AnyObject, Sendable {}\n"] + (valueIsInKit ? [valueClass] : []) + panelInKit + (libraryHolds ? halls : [])
		let app = ["import Kit\nimport SafeDI\n"] + (valueIsInKit ? [] : [valueClass]) + panelInApp + (libraryHolds ? [] : halls) + guests + [root]
		return [
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probe of `draw`’s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let hall = draw.source.isForwarded ? "root.hallBuilder.instantiate(\(draw.typePrefix)Db())" : "root.hall"
		let given = (draw.source.isAboveHall ? "root.db" : "hall.db") + (draw.source.isLazy ? ".instance" : "")
		let siblings = switch draw.siblings {
		case .none: [(read: String, object: String, expected: String)]()
		case .pageTakesLamp: [
				(read: "hall.atlas.page.lamp", object: "hall.lamp", expected: "the same"),
				(read: "hall.lamp.atlas", object: "hall.atlas", expected: "none"),
			]
		case .hallHoldsOptionalAtlas: [
				(read: "hall.atlas.flatMap { $0.lamp }", object: "hall.lamp", expected: draw.hallDeclaresLampFirst ? "the same" : "none"),
				(read: "hall.lamp.atlas", object: "hall.atlas", expected: draw.hallDeclaresLampFirst ? "none" : "the same"),
			]
		}
		// Each object that the probe reads, the one it is compared with, and what that says.
		let panel = draw.panelIsOnShelf ? "\(draw.panelHolding.step(to: "shelf")).panel" : draw.panelHolding.step(to: "panel")
		let reads = [(read: "hall.\(panel).\(draw.isRenamed ? "kept" : "db")", object: "given", expected: "the same")]
			+ (draw.hasRow ? [(read: "hall.row.db", object: "given", expected: "the same")] : [])
			+ siblings
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "dbs",
			expression: """
			{ () -> String in
			    let root = \(draw.typePrefix)Root\(draw.isMock ? ".mock" : "")()
			    let hall = \(hall)
			    func object(_ value: AnyObject??) -> AnyObject? { value ?? nil }
			    guard let given = object(\(given)) else { return "nothing is given" }
			    func name(_ value: AnyObject??, _ other: AnyObject?) -> String { object(value).map { $0 === other ? "the same" : "another" } ?? "none" }
			    return [\(reads.map { "name(\($0.read), \($0.object))" }.joined(separator: ", "))].joined(separator: ", ")
			}()
			""",
			expected: reads.map(\.expected).joined(separator: ", "),
		)
	}
}
