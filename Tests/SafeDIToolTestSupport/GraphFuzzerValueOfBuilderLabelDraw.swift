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

/// The draw of a value that a mock can’t build, under a label that stands for something else too. `Lamp`, `Bulb`, `Mark`, `Tag`
/// and `Motor` aren’t `@Instantiable`. A test sets the first four through the overrides of the mock. Each graph holds four
/// shapes, whose types have names of their own:
///
/// - One label for a value and a builder: `Desk`, and in half the graphs `Hall`, needs `lamp: SendableInstantiator<Card>`,
///   and `Reader`, which `Hall` and `Card` build under one label or two, receives `lamp: Lamp?` only if available. In half the
///   graphs `Card` receives it too. `Screen` (`generateMock: true`) builds `Hall` and `Desk`, each in one of five wrappers. In
///   half the graphs `Lobby`, which builds `Hall` in a thread-safe builder, has a mock as well. Both also build `Plate`, which
///   instantiates `lamp` only if available and gets the set value where no type receives it.
/// - One label for two properties on a loop: `Street`’s `Door` builds `Porch`, which instantiates `bulb` only if available and
///   whose thread-safe builder makes `Shelf`, which builds `Porch` again. Both name the property `porch`, but the two differ
///   in the type that they name (`Porch`, `any Opening` or `any Closing`) or in the kind of their wrapper, the erased builders
///   included.
/// - A mocked type that needs the builder itself: `Stage` receives `mark: SendableInstantiator<Page>`, and `Page` stands on a
///   loop of one to three links, the last of which receives `mark: Mark?` only if available and makes `Page` again in a
///   thread-safe builder. `Stage` builds one of the links too, as the property that the loop builds it as or as one of its
///   own.
/// - A second mock that changes nothing for the first: `Depot` builds `Garage`, which instantiates `tag` only if available,
///   twice, and `Shed`, which builds a `Motor` that `mock()` takes. In most graphs `Office` has a mock, builds `Shed`
///   in a wrapper of its own and receives a `motor` in half of them.
///
/// The probes set one value in the overrides of `Screen`, `Street`, `Stage` and `Depot` and read the name of the value that
/// each reader holds, two rounds of a loop deep. The draw’s own properties say which readers hold the set value
/// (`hallReaderGetsValue` and its neighbors). SafeDI 2.4.6 reads the same but in three places where it gives `nil` for the
/// set value in some of the graphs: `Plate`, the `Reader` of a `Card` where `Hall`, in a thread-safe wrapper, builds its
/// `Reader` under another label, and what `Stage`’s builder leads to. An app that builds a value of the label above the
/// builder can’t hold the first or the third shape: SafeDI refuses it, since the builder hides the value.
///
/// Every type’s name starts with `B<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: always, `Hall` and `Plate` beneath `Lobby` and `Screen`, `Reader` beneath `Card` and `Hall`, and `Porch` beneath
///   `Door` and `Shelf` (seeds 0, 1 and 2).
///
/// Cells not drawn, each with its reason:
/// - A `Porch` on the loop as two properties that the mock makes in one function: the later one hides the value from both, so
///   the mock has no use for an override. A `Porch` that `Door` builds in a thread-safe wrapper: the mock takes none either.
/// - A value that isn’t `Sendable`: a mock that hands it to a thread-safe function doesn’t compile.
/// - A second mock of a library’s type: `SafeDIToolMockUnprovidedValueTests` holds it.
/// - A public mock: it takes a builder of the value, which `GraphFuzzerMockValueInTwoFormsDraw` draws.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`), not every permutation.
/// - The integrations apart: both write the mocks of a single module alike.
enum GraphFuzzerValueOfBuilderLabelDraw {
	/// "BuildLab" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C644C6162

	/// How a type builds another.
	enum Edge: CaseIterable, Equatable {
		case value
		case lazy
		case sendableLazy
		case instantiator
		case sendableInstantiator

		var isThreadSafe: Bool {
			switch self {
			case .sendableInstantiator, .sendableLazy:
				true
			case .value, .instantiator, .lazy:
				false
			}
		}

		var isBuilder: Bool {
			switch self {
			case .instantiator, .sendableInstantiator:
				true
			case .value, .lazy, .sendableLazy:
				false
			}
		}

		/// The type of a property that holds `type`, or the protocol `existential` that it conforms to, across this edge.
		func spelling(of type: String, as existential: String? = nil) -> String {
			let held = existential.map { "any \($0)" } ?? type
			let builtType = (existential == nil ? "<" : "<(), ") + held + ">"
			return switch self {
			case .value:
				held
			case .lazy:
				"LazilyInstantiated<\(held)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(held)>"
			case .instantiator:
				(existential == nil ? "Instantiator" : "ErasedInstantiator") + builtType
			case .sendableInstantiator:
				(existential == nil ? "SendableInstantiator" : "SendableErasedInstantiator") + builtType
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy, .sendableLazy:
				".instance"
			}
		}
	}

	/// How a type on the second shape’s loop holds `Porch`.
	struct PorchProperty: Equatable {
		let edge: Edge
		/// The protocol that the property’s type names, or `nil` where it names `Porch`.
		let existential: String?

		/// Whether a mock makes both properties in one function: it does where they name one type and are alike a builder or
		/// not.
		func sharesFunction(with other: PorchProperty) -> Bool {
			existential == other.existential && (edge == other.edge || !edge.isBuilder && !other.edge.isBuilder)
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Screen` builds `Hall`.
		let hallEdge: Edge
		/// How `Screen` builds `Desk`.
		let deskEdge: Edge
		/// Whether `Card` receives `lamp` itself.
		let cardReadsValue: Bool
		/// Whether `Hall` needs the builder of `Card`.
		let hallNeedsCard: Bool
		/// Whether `Hall` builds `Reader` under the label that `Card` does.
		let hallReaderHasLabelOfCards: Bool
		/// Whether `Lobby` has a mock.
		let isLobbyMocked: Bool
		/// How `Door` builds `Porch`.
		let firstPorch: PorchProperty
		/// How `Shelf` builds `Porch` again.
		let laterPorch: PorchProperty
		/// How `Street` builds `Door`.
		let doorEdge: Edge
		/// How many links the loop through `Page` has.
		let linkCount: Int
		/// Which of them `Stage` builds.
		let enteredLink: Int
		/// Whether it does so under a label that no type of the loop uses.
		let entersLoopByPropertyOfItsOwn: Bool
		/// How `Stage` builds the link under a label of its own.
		let entryEdge: Edge
		/// How `Depot` builds the first `Garage`.
		let garageEdge: Edge
		/// How `Depot` builds `Shed`.
		let shedEdge: Edge
		/// How `Office` builds `Shed`, or `nil` where there is no `Office`.
		let officeShedEdge: Edge?
		/// Whether `Office` receives a `motor`.
		let officeReceivesMotor: Bool
		/// Whether every type’s declaration order is reversed.
		let isReversed: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"B\(seed)_"
		}

		/// Whether the `Reader` that `Hall` builds gets the set value. The builder that `Hall` needs hides it.
		var hallReaderGetsValue: Bool {
			!hallNeedsCard
		}

		/// Whether the `Reader`s that a `Card` builds get it. A thread-safe function has to hold it already, for a `Reader` that
		/// the mock builds as it does those or that no builder hides it from.
		var cardReadersGetValue: Bool {
			hallEdge.isThreadSafe && (hallReaderHasLabelOfCards || !hallNeedsCard)
		}

		/// Whether the first `Garage` gets it: not in a thread-safe function while another of the mock takes `motor`.
		var garageGetsValue: Bool {
			!garageEdge.isThreadSafe || !shedEdge.isThreadSafe
		}

		/// The label under which `Hall` builds `Reader`.
		var hallReaderLabel: String {
			hallReaderHasLabelOfCards ? "reader" : "peek"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let inner = [Edge.value, .instantiator, .lazy]
		let mostlyThreadSafe = Edge.allCases + [.sendableInstantiator, .sendableLazy]
		let porchProperties = Edge.allCases.flatMap { edge in
			[nil, "Opening", "Closing"].map { PorchProperty(edge: edge, existential: $0) }
		}
		let firstPorch = random.element(of: porchProperties.filter { !$0.edge.isThreadSafe })
		let linkCount = random.integer(in: 1...3)
		return Draw(
			seed: seed,
			hallEdge: random.element(of: mostlyThreadSafe),
			deskEdge: random.element(of: Edge.allCases),
			cardReadsValue: random.percentChance(50),
			hallNeedsCard: random.percentChance(50),
			hallReaderHasLabelOfCards: random.percentChance(75),
			isLobbyMocked: random.percentChance(50),
			firstPorch: firstPorch,
			laterPorch: random.element(of: porchProperties.filter { !firstPorch.sharesFunction(with: $0) }),
			doorEdge: random.element(of: inner),
			linkCount: linkCount,
			enteredLink: random.integer(in: 0...(linkCount - 1)),
			entersLoopByPropertyOfItsOwn: random.percentChance(50),
			entryEdge: random.element(of: Edge.allCases),
			garageEdge: random.element(of: mostlyThreadSafe),
			shedEdge: random.element(of: Edge.allCases),
			officeShedEdge: random.percentChance(85) ? random.element(of: mostlyThreadSafe) : nil,
			officeReceivesMotor: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, isMocked: Bool = false, _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			@Instantiable\(isMocked ? "(generateMock: true)" : "")
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		func built(_ name: String, _ edge: Edge, label: String? = nil) -> (attribute: String, label: String, type: String) {
			("@Instantiated", label ?? name.lowercased(), edge.spelling(of: prefix + name))
		}
		func porch(_ property: PorchProperty) -> (attribute: String, label: String, type: String) {
			(property.existential == nil ? "@Instantiated" : "@Instantiated(fulfilledByType: \"\(prefix)Porch\")", "porch", property.edge.spelling(of: "\(prefix)Porch", as: property.existential.map { prefix + $0 }))
		}
		func received(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			("@Received(onlyIfAvailable: true)", label, "\(prefix)\(type)?")
		}
		func declared(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			("@Instantiated(onlyIfAvailable: true)", label, "\(prefix)\(type)?")
		}
		let needsCard = (attribute: "@Received", label: "lamp", type: "SendableInstantiator<\(prefix)Card>")
		let needsPage = (attribute: "@Received", label: "mark", type: "SendableInstantiator<\(prefix)Page>")
		let values = ["Lamp: Sendable", "Bulb: Sendable", "Tag: Sendable", "Motor: Sendable", "Mark: Sendable"].map { value in
			"""
			public final class \(prefix)\(value) {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			"""
		}
		let protocols = """
		public protocol \(prefix)Opening: Sendable { var porch: \(prefix)Porch { get } }
		public protocol \(prefix)Closing: Sendable { var porch: \(prefix)Porch { get } }
		extension \(prefix)Porch: \(prefix)Opening, \(prefix)Closing { public var porch: \(prefix)Porch { self } }

		"""
		func link(_ index: Int) -> String {
			"Link\(index)"
		}
		let entry = built(link(draw.enteredLink), draw.entersLoopByPropertyOfItsOwn ? draw.entryEdge : .value, label: draw.entersLoopByPropertyOfItsOwn ? "entry" : nil)
		let declarations: [String] = [
			type("Screen", isMocked: true, [built("Hall", draw.hallEdge), built("Desk", draw.deskEdge), built("Plate", .value)]),
			type("Lobby", isMocked: draw.isLobbyMocked, [built("Hall", .sendableInstantiator), built("Plate", .value)]),
			type("Card", [built("Desk", .value), built("Reader", .value)] + (draw.cardReadsValue ? [received("lamp", "Lamp")] : [])),
			type("Desk", [needsCard]),
			type("Hall", [built("Reader", .value, label: draw.hallReaderLabel)] + (draw.hallNeedsCard ? [needsCard] : [])),
			type("Reader", [received("lamp", "Lamp")]),
			type("Street", isMocked: true, [built("Door", draw.doorEdge)]),
			type("Door", [porch(draw.firstPorch)]),
			type("Porch", [built("Shelf", .sendableInstantiator), declared("bulb", "Bulb")]),
			type("Shelf", [porch(draw.laterPorch)]),
			type("Stage", isMocked: true, [needsPage, entry]),
			type("Plate", [declared("lamp", "Lamp")]),
			type("Page", [built(link(0), .value)]),
		] + (0..<draw.linkCount).map { index in
			type(link(index), index + 1 < draw.linkCount ? [built(link(index + 1), .value)] : [built("Page", .sendableInstantiator, label: "again"), received("mark", "Mark")])
		} + [
			type("Depot", isMocked: true, [built("Garage", draw.garageEdge), built("Garage", .value, label: "spare"), built("Shed", draw.shedEdge)]),
			type("Garage", [declared("tag", "Tag")]),
			type("Shed", [("@Instantiated", "motor", "\(prefix)Motor")]),
		] + (draw.officeShedEdge.map { [type("Office", isMocked: true, [built("Shed", $0)] + (draw.officeReceivesMotor ? [("@Received", "motor", "\(prefix)Motor")] : []))] } ?? [])
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + (values + [protocols] + declarations).joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`’s graph, one for each mock whose value it sets.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func probe(_ name: String, _ statements: [String], _ reads: [(value: String, name: String)]) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let read = "return [\(reads.map(\.value).joined(separator: ", "))].map { $0?.name ?? \"nil\" }.joined(separator: \" \")"
			return .init(name: name, expression: "{ () -> String in \((statements + [read]).joined(separator: "; ")) }()", expected: reads.map(\.name).joined(separator: " "))
		}
		func mock(_ name: String, _ label: String, _ type: String, taking argument: String = "") -> String {
			"let mock = \(prefix)\(name).mock(\(argument)safeDIOverrides: .init(\(label): \(prefix)\(type)(\"set\")))"
		}
		func name(ifSet isSet: Bool) -> String {
			isSet ? "set" : "nil"
		}
		let labelOfLamp = "lamp_\(prefix)Lamp"
		let labelOfMark = "mark_\(prefix)Mark"
		let linksBelow = (draw.enteredLink..<draw.linkCount).dropFirst().map { ".link\($0)" }.joined()
		let entered = draw.entersLoopByPropertyOfItsOwn ? "mock.entry\(draw.entryEdge.step)" : "mock.link\(draw.enteredLink)"
		let links = (0..<draw.linkCount).map { ".link\($0)" }.joined()
		return [
			probe("screen", [mock("Screen", labelOfLamp, "Lamp"), "let hall = mock.hall\(draw.hallEdge.step)", "let card = mock.desk\(draw.deskEdge.step).lamp.instantiate()", "let next = card.desk.lamp.instantiate()"], [
				("mock.plate.lamp", name(ifSet: !draw.hallReaderGetsValue && !draw.cardReadersGetValue)),
				("hall.\(draw.hallReaderLabel).lamp", name(ifSet: draw.hallReaderGetsValue)),
				("card.reader.lamp", name(ifSet: draw.cardReadersGetValue)),
				("next.reader.lamp", name(ifSet: draw.cardReadersGetValue)),
			] + (draw.cardReadsValue ? [("card.lamp", "nil"), ("next.lamp", "nil")] : [])),
			probe("street", [mock("Street", "bulb", "Bulb"), "let porch = mock.door\(draw.doorEdge.step).porch\(draw.firstPorch.edge.step)\(draw.firstPorch.existential == nil ? "" : ".porch")", "let next = porch.shelf.instantiate().porch\(draw.laterPorch.edge.step)\(draw.laterPorch.existential == nil ? "" : ".porch")"], [
				("porch.bulb", "set"), ("next.bulb", "nil"),
			]),
			probe("stage", [mock("Stage", labelOfMark, "Mark"), "let first = mock.mark.instantiate()\(links)", "let entered = \(entered)\(linksBelow)"], [
				("first.mark", "set"),
				("first.again.instantiate()\(links).mark", "set"),
				("entered.mark", "nil"),
				("entered.again.instantiate()\(links).mark", "nil"),
			]),
			probe("depot", [mock("Depot", "tag", "Tag", taking: "motor: \(prefix)Motor(\"motor\"), ")], [
				("mock.garage\(draw.garageEdge.step).tag", name(ifSet: draw.garageGetsValue)),
				("mock.spare.tag", "set"),
			]),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "value of a builder’s label, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
