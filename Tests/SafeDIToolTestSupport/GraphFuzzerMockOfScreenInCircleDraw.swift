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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s screen that leads back to itself, holds a place that the app
/// fills, and has both its own tree and its own mock: `@Instantiable(generateDependencyTree: true, generateMock: true)`.
///
/// `Kit` declares the `Footer` protocol, the `Badge` class, which SafeDI can’t build there, and the `Screen`. `Screen` makes a
/// `Footer` or a `Badge`, which a test hands its mock, and a builder of the next `Screen`, itself or through a `Door`. Every type’s
/// name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// The place’s label is often the one that the Manual writes, the type’s name and `Builder`: `t7_FooterBuilder` for `T7_Footer`. It
/// keeps the seed’s prefix, as the mock names its parameter, and what it keeps of it, after the type that the place gives.
///
/// What the probe reads: whether the first `Screen` of the mock, and the next one that it opens, hold the object that the test
/// hands the mock.
///
/// The axes of the shape matrix the draw draws:
/// - The place’s form: drawn, the value itself, a lazy value or a builder, of a protocol or of a class.
/// - The place’s label: drawn, `<type>Builder`, `<type>SendableBuilder`, `<type>`, or another word.
/// - The way back to `Screen`: drawn, from `Screen` itself, through a `Door`, or none.
/// - Whether the `Door` holds a place of the same label and type: drawn.
/// - Whether a `Row` beneath `Screen` receives the place’s value: drawn.
/// - Whether a `Corner` beneath `Screen` declares a place of the same label that the app may leave empty: drawn.
/// - Whether the builder of the way back is a `SendableInstantiator`: drawn.
/// - Declaration order: drawn, the place before or after the builder, and the `Row` between them or at the end.
/// - Who may call the mock: drawn, the library (`generateMock: true`) or also the app (`.public`).
/// - Whether the app holds the `Screen` and fills its place: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Screen` without its own tree: its mock takes the place’s value from the code that the draws of mocks in one module judge.
/// - An app that fills a place of the `Badge` class: how an app builds a library’s class is the fill draws’ own.
/// - `Instantiator` of a protocol: Swift refuses it, as a protocol isn’t `Instantiable`.
/// - A builder of a protocol without `fulfilledByType:`: the macro refuses it.
/// - A `Row` that receives a lazy place: what a type beneath gets of a lazy value is the lazy draws’ own.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerMockOfScreenInCircleDraw {
	/// "MockLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D6F636B4C6F6F70

	/// What `Screen` declares as its place.
	enum Place: CaseIterable, Equatable {
		case value
		case lazyValue
		case builder
		case sendableBuilder
		case valueOfClass
		case builderOfClass

		/// Whether the place is of the `Badge` class, and not of the `Footer` protocol.
		var isOfClass: Bool {
			switch self {
			case .value, .lazyValue, .builder, .sendableBuilder: false
			case .valueOfClass, .builderOfClass: true
			}
		}

		/// The attribute and the type of the property, for the name of the type that the place gives.
		func declaration(of type: String) -> (attribute: String, type: String) {
			switch self {
			case .value: (attribute: "@Instantiated", type: "any \(type)")
			case .lazyValue: (attribute: "@Instantiated", type: "LazilyInstantiated<any \(type)>")
			case .builder: (attribute: "@Instantiated(fulfilledByType: \"\(type)\")", type: "ErasedInstantiator<(), any \(type)>")
			case .sendableBuilder: (attribute: "@Instantiated(fulfilledByType: \"\(type)\")", type: "SendableErasedInstantiator<(), any \(type)>")
			case .valueOfClass: (attribute: "@Instantiated", type: type)
			case .builderOfClass: (attribute: "@Instantiated", type: "Instantiator<\(type)>")
			}
		}

		/// What reads the object from the property.
		var read: String {
			switch self {
			case .value, .valueOfClass: ""
			case .lazyValue: ".instance"
			case .builder, .sendableBuilder, .builderOfClass: ".instantiate()"
			}
		}
	}

	/// How the place is named, after the type that it gives.
	enum Label: CaseIterable, Equatable {
		case typeAndBuilder
		case typeAndSendableBuilder
		case type
		case anotherWord
	}

	/// What leads from a `Screen` to the next one.
	enum Circle: CaseIterable, Equatable {
		case none
		case ofScreen
		case throughDoor
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let place: Place
		let label: Label
		let circle: Circle
		/// Whether the `Door` holds the place too.
		let doorHasPlace: Bool
		/// Whether `Screen` holds a `Row`, which receives the place’s value.
		let hasRow: Bool
		let circleIsSendable: Bool
		let screenDeclaresPlaceFirst: Bool
		let screenDeclaresRowLast: Bool
		let mockIsPublic: Bool
		/// Whether the app’s root holds a `Screen`.
		let screenIsInApp: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Screen` holds a `Corner`, whose place of the same label and type may stay empty.
		let hasCorner: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// The name of the type that the place gives.
		var typeOfPlace: String {
			typePrefix + (place.isOfClass ? "Badge" : "Footer")
		}

		var labelOfPlace: String {
			switch label {
			case .typeAndBuilder: "\(typeInLabel)Builder"
			case .typeAndSendableBuilder: "\(typeInLabel)SendableBuilder"
			case .type: typeInLabel
			case .anotherWord: "bottom"
			}
		}

		/// The labels of the mock’s parameters that hand it the place’s value. A place in `@Sendable` code takes the second, and a
		/// public mock’s first `Screen` stands outside it. Where the `Corner`’s place takes the
		/// label for its override, the mock ends its parameter’s with a `_`.
		var mockParameters: [String] {
			labelsOfBuilders.map { declaresPlaceAgainInCorner && $0 == labelOfPlace ? "\($0)_" : $0 }
		}

		/// The labels that the type’s name gives those parameters.
		private var labelsOfBuilders: [String] {
			let placeIsSendable = place == .sendableBuilder
			let circleIsSendable = circle != .none && circleIsSendable
			return (placeIsSendable || circleIsSendable && !mockIsPublic ? [] : ["\(typeInLabel)Builder"])
				+ (placeIsSendable || circleIsSendable ? ["\(typeInLabel)SendableBuilder"] : [])
		}

		/// The name of the place’s type as a label starts with it.
		private var typeInLabel: String {
			"t\(typeOfPlace.dropFirst())"
		}

		/// Whether the draw holds what SafeDI wrote a name twice for: an own mock that only the library calls, a way back to the
		/// `Screen`, and a place named as the mock’s parameter for the place’s type is.
		var declaresPlaceNamedAsItsBuilder: Bool {
			labelsOfBuilders.contains(labelOfPlace) && circle != .none && !mockIsPublic
		}

		/// Whether the draw holds the other shape that SafeDI wrote a name twice for: an own mock that only the library calls, whose
		/// override for the `Corner`’s place has the label of the `Screen`’s own place.
		var declaresPlaceAgainInCorner: Bool {
			hasCorner && !mockIsPublic
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let place = random.element(of: Place.allCases)
		let circle = random.percentChance(80) ? random.element(of: [Circle.ofScreen, .throughDoor]) : .none
		return Draw(
			seed: seed,
			place: place,
			label: random.percentChance(60) ? .typeAndBuilder : random.element(of: [.typeAndSendableBuilder, .type, .anotherWord]),
			circle: circle,
			doorHasPlace: circle == .throughDoor && random.percentChance(50),
			hasRow: place != .lazyValue && random.percentChance(40),
			circleIsSendable: random.percentChance(20),
			screenDeclaresPlaceFirst: random.percentChance(50),
			screenDeclaresRowLast: random.percentChance(50),
			mockIsPublic: random.percentChance(30),
			screenIsInApp: !place.isOfClass && random.percentChance(60),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			hasCorner: random.percentChance(30),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "mock of a screen in a circle, seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		typealias Member = (attribute: String, label: String, type: String)
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			"""
			\(macro)
			public final class \(prefix)\(type): Instantiable, @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func builder(of type: String, as label: String) -> Member {
			(attribute: "@Instantiated", label: label, type: "\(draw.circleIsSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)\(type)>")
		}
		let placeDeclaration = draw.place.declaration(of: draw.typeOfPlace)
		let place = (attribute: placeDeclaration.attribute, label: draw.labelOfPlace, type: placeDeclaration.type)
		let row = (attribute: "@Instantiated", label: "row", type: "\(prefix)Row")
		let wayBack = switch draw.circle {
		case .none: [Member]()
		case .ofScreen: [builder(of: "Screen", as: "nextBuilder")]
		case .throughDoor: [builder(of: "Door", as: "doorBuilder")]
		}
		let rows = (draw.hasRow ? [row] : []) + (draw.hasCorner ? [(attribute: "@Instantiated", label: "corner", type: "\(prefix)Corner")] : [])
		let screen = declaration(
			of: "Screen",
			macro: "@Instantiable(generateDependencyTree: true, generateMock: \(draw.mockIsPublic ? ".public" : "true"))",
			(draw.screenDeclaresPlaceFirst ? [place] : wayBack) + (draw.screenDeclaresRowLast ? [] : rows) + (draw.screenDeclaresPlaceFirst ? wayBack : [place]) + (draw.screenDeclaresRowLast ? rows : []),
		)
		let door = draw.circle == .throughDoor ? [declaration(of: "Door", (draw.doorHasPlace ? [place] : []) + [builder(of: "Screen", as: "nextBuilder")])] : []
		let rowDeclaration = draw.hasRow ? [declaration(of: "Row", [(attribute: "@Received", label: place.label, type: place.type)])] : []
		let corner = draw.hasCorner ? [declaration(of: "Corner", [(
			attribute: "@Instantiated(onlyIfAvailable: true)",
			label: place.label,
			type: draw.place.isOfClass ? "\(draw.typeOfPlace)?" : "(any \(draw.typeOfPlace))?",
		)])] : []
		let next = switch draw.circle {
		case .none: ""
		case .ofScreen: "\n    screens.append(screens[0].nextBuilder.instantiate())"
		case .throughDoor: "\n    screens.append(screens[0].doorBuilder.instantiate().nextBuilder.instantiate())"
		}
		let reads = ["$0.\(place.label)\(draw.place.read)"]
			+ (draw.hasRow ? ["$0.row.\(place.label)\(draw.place.read)"] : [])
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Footer: AnyObject, Sendable {}\n",
			"public final class \(prefix)Badge: Instantiable, @unchecked Sendable {\n    public init() {}\n}\n",
			screen,
		] + door + rowDeclaration + corner + ["""
		#if DEBUG
		    private final class \(prefix)HandedFooter: \(prefix)Footer, @unchecked Sendable {}

		    /// What the mock’s screens hold of the object that it is handed.
		    public func t\(draw.seed)_screensOfMock() -> String {
		        let handed = \(draw.place.isOfClass ? "\(prefix)Badge" : "\(prefix)HandedFooter")()
		        \(draw.circle == .none ? "let" : "var") screens = [\(prefix)Screen.mock(\(draw.mockParameters.map { "\($0): { handed }" }.joined(separator: ", ")))]\(next.replacingOccurrences(of: "\n    ", with: "\n        "))
		        return screens.map { [\(reads.map { "\($0) === handed ? \"the same\" : \"another\"" }.joined(separator: ", "))].joined(separator: ", ") }.joined(separator: ", ")
		    }
		#endif

		"""]
		let fill = draw.screenIsInApp ? ["""
		@Instantiable(fulfillingAdditionalTypes: [\(prefix)Footer.self])
		public final class \(prefix)AppFooter: \(prefix)Footer, Instantiable, @unchecked Sendable {
		    public init() {}
		}

		"""] : []
		let app = ["import Kit\nimport SafeDI\n"] + fill
			+ [declaration(of: "Root", macro: "@Instantiable(isRoot: true)", draw.screenIsInApp ? [(attribute: "@Instantiated", label: "screen", type: "\(prefix)Screen")] : [])]
		return [
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probe of `draw`’s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let countOfReads = (draw.circle == .none ? 1 : 2) * (draw.hasRow ? 2 : 1)
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "screens",
			expression: "t\(draw.seed)_screensOfMock()",
			expected: Array(repeating: "the same", count: countOfReads).joined(separator: ", "),
		)
	}
}
