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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of one loop in the tree of a library type, `House`, where several
/// types above the loop and in it make a `Lamp`, and types read the nearest one in every round.
///
/// `House` opens `Passage`, which opens `Room`, directly or through `Hall`, and `Room` opens `Passage` again. SafeDI has handed
/// a later round the `Lamp` of an earlier one, or none, where `Room` makes one and a type further up does too, where a type
/// on the way receives it, or where the first round has none. Every type's name starts with `S<seed>_`, so that the
/// comparator compiles many seeds' graphs into one batch.
///
/// By the draw no place is left `nil`: the app fills `Passage`'s or `Room`'s `window` with a `Pane`, and the other's `poster`
/// with a `Print`. The probes go round the loop from `Root` and name, for each type that reads a `Lamp` or a `User`, the
/// instance on the way whose it is. `expectations_areWhatOneModuleReads_inTheFloorsSeeds` holds them against the same types
/// in one module.
///
/// The axes of the shape matrix the draw draws:
/// - The form of each step round the loop, and of the step into it: by value, lazy, a builder or a `Sendable` one.
/// - Which of `Root`, `House` and `Room` make a `Lamp`, one, two or all.
/// - Which types of the loop receive the `Lamp` themselves, only if available, beside the `Pane`, which may require it.
/// - Which type holds the `window`, its form, and whether the other holds a second place.
/// - Whether `Passage` or `Room` is opened with a `User` of its own each round, which the `Pane` reads.
/// - Declaration order: every type's properties are shuffled, and the draw's tests turn them round.
/// - The setting `generatePlainDependencyTreeInitializers` in the library: drawn, on in a fifth of the seeds.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A second loop, or a loop through another library: `GraphFuzzerLoopInsideLoopDraw` and `GraphFuzzerSeveralWaysRoundDraw`
///   draw them.
/// - A loop that no builder closes, and a required `Lamp` that the first round has none of: SafeDI refuses them in one
///   module too.
/// - Spellings of the label's type: the tool finds the declaration by its label.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerValueOfEachRoundDrawTests`), with its other tests in
/// about 190 s of processor time in a debug build.
enum GraphFuzzerValueOfEachRoundDraw {
	/// "EachRoun" in ASCII.
	static let randomSeedMask: UInt64 = 0x45616368526F756E

	/// The types on the way round, `Root` aside.
	enum WayType: String, CaseIterable {
		case house = "House"
		case passage = "Passage"
		case hall = "Hall"
		case room = "Room"

		var label: String {
			rawValue.lowercased()
		}
	}

	/// Where a `Lamp` is made.
	enum LampMaker: CaseIterable {
		case root
		case house
		case room
	}

	/// How a type holds the next.
	enum Form: CaseIterable {
		case value
		case lazy
		case builder
		case sendableBuilder

		var isBuilder: Bool {
			switch self {
			case .builder, .sendableBuilder: true
			case .value, .lazy: false
			}
		}
	}

	/// How a type holds the place that only the app can fill.
	enum WindowForm: CaseIterable {
		case required
		case onlyIfAvailable
		case lazy
		case builder
		case sendableBuilder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `House` holds `Passage`, `Passage` or its `Hall` holds `Room`, and `Room` holds `Passage`.
		let houseForm: Form
		let passageForm: Form
		let roomForm: Form
		let hasHall: Bool
		let lampMakers: [LampMaker]
		/// The types that receive the `Lamp` themselves, only if available.
		let lampReceivers: [WayType]
		let paneRequiresLamp: Bool
		/// `Passage` or `Room`.
		let windowOwner: WayType
		let windowForm: WindowForm
		/// Whether the type of the two that doesn't hold the `window` holds a `poster`.
		let hasPoster: Bool
		/// The type that is opened with a `User`.
		let userOwner: WayType?
		let hasReadableInitializers: Bool
		/// What the order of every type's properties is drawn from.
		let orderSeed: UInt64
		var propertiesAreReversed = false
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		var posterOwner: WayType? {
			hasPoster ? (windowOwner == .passage ? .room : .passage) : nil
		}

		/// The type that `type` opens, and how.
		func next(after type: WayType) -> (type: WayType, form: Form) {
			switch type {
			case .house: (.passage, houseForm)
			case .passage: hasHall ? (.hall, .value) : (.room, passageForm)
			case .hall: (.room, passageForm)
			case .room: (.passage, roomForm)
			}
		}

		func makesLamp(_ type: WayType) -> Bool {
			switch type {
			case .house: lampMakers.contains(.house)
			case .room: lampMakers.contains(.room)
			case .passage, .hall: false
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let forms: [Form] = random.percentChance(60) ? [.value, .builder, .builder, .lazy] : [.value, .builder, .sendableBuilder, .sendableBuilder]
		let passageForm = random.element(of: forms)
		var roomForm = random.element(of: forms)
		if !passageForm.isBuilder, !roomForm.isBuilder {
			roomForm = .builder
		}
		let houseForm = random.element(of: forms)
		let lampMakers = random.element(of: [[LampMaker.room], [.house, .room], [.house, .room], [.root, .room], [.root], [.house], [.root, .house], [.root, .house, .room]])
		let windowOwner = random.element(of: [WayType.passage, .passage, .room])
		let firstRoundHasLamp = lampMakers != [.room] || windowOwner == .room
		let hasHall = random.percentChance(40)
		let receivers = WayType.allCases.filter { type in
			switch type {
			case .house: false
			case .passage: random.percentChance(35)
			case .hall: hasHall && random.percentChance(35)
			case .room: !lampMakers.contains(.room) && random.percentChance(35)
			}
		}
		let canOpenPassageWithUser = houseForm.isBuilder && roomForm.isBuilder
		let userOwner: WayType? = random.percentChance(50) ? (canOpenPassageWithUser ? .passage : passageForm.isBuilder ? .room : nil) : nil
		return Draw(
			seed: seed,
			houseForm: houseForm,
			passageForm: passageForm,
			roomForm: roomForm,
			hasHall: hasHall,
			lampMakers: lampMakers,
			lampReceivers: receivers,
			paneRequiresLamp: firstRoundHasLamp && random.percentChance(33),
			windowOwner: windowOwner,
			windowForm: random.element(of: [.required, .onlyIfAvailable, .onlyIfAvailable, .lazy, .builder, .sendableBuilder]),
			hasPoster: random.percentChance(25),
			userOwner: userOwner,
			hasReadableInitializers: random.percentChance(20),
			orderSeed: UInt64(random.integer(in: 0...999_999)),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle, or, for `inOneModule`, of the same types in one module without library
	/// types, where every place is filled.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		let (library, app) = declarations(of: draw, inOneModule: inOneModule)
		return GraphFuzzerTemplateOracle.Graph(
			name: "value of each round seed \(draw.seed)\(inOneModule ? " in one module" : "")",
			modules: inOneModule
				? [GraphFuzzerDrawnType.module("App", library + app)]
				: [
					GraphFuzzerDrawnType.module("Home", library + (draw.hasReadableInitializers ? [GraphFuzzerDrawnType.readableInitializersConfiguration] : [])),
					GraphFuzzerDrawnType.module("App", app, dependencies: ["Home"]),
				],
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The probes of `draw`'s graph: whose `Lamp` and whose `User` each type reads that the way round from `Root` meets.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		var probes = [GraphFuzzerTemplateDraw.ProbePath]()
		var statements = "let root = \(prefix)Root(); let house = root.house; "
		var names = ["root", "house"]
		var lampHolders = (draw.lampMakers.contains(.root) ? ["root"] : []) + (draw.lampMakers.contains(.house) ? ["house"] : [])
		var userHolders = [String]()
		var type = WayType.house
		func probe(_ reader: String, _ label: String, expression: String, holders: [String]) {
			let comparisons = holders.reversed().map { "if read === \($0).\(label) { return \"\(label) of \($0)\" }; " }.joined()
			probes.append(GraphFuzzerTemplateDraw.ProbePath(
				name: "\(label) of \(reader) at " + names.dropFirst().joined(separator: " "),
				expression: "{ () -> String in \(statements)return withExtendedLifetime((\(names.joined(separator: ", ")))) { \(expression)guard let read else { return \"no \(label)\" }; \(comparisons)return \"another \(label)\" } }()",
				expected: holders.last.map { "\(label) of \($0)" } ?? "no \(label)",
			))
		}
		while names.count < longestWalk {
			let (next, form) = draw.next(after: type)
			let name = "\(next.label)At\(names.count)"
			let last = names[names.count - 1]
			let isOpenedWithUser = draw.userOwner == next
			statements += "let \(name) = " + (form.isBuilder ? "\(last).\(next.label)Builder.instantiate(\(isOpenedWithUser ? "\(prefix)User()" : ""))" : "\(last).\(next.label)\(form == .lazy ? ".instance" : "")") + "; "
			names.append(name)
			type = next
			if draw.lampReceivers.contains(type) {
				probe("the type itself", "lamp", expression: "let read: \(prefix)Lamp? = \(name).lamp; ", holders: lampHolders)
			}
			if draw.makesLamp(type) {
				lampHolders.append(name)
			}
			if isOpenedWithUser {
				userHolders.append(name)
			}
			if draw.windowOwner == type {
				let window = switch draw.windowForm {
				case .required, .onlyIfAvailable: "window"
				case .lazy: "window.instance"
				case .builder, .sendableBuilder: "windowBuilder.instantiate()"
				}
				let pane = "let place: (any \(prefix)Window)? = \(name).\(window); guard let pane = place as? \(prefix)Pane else { return \"nil\" }; "
				probe("the pane", "lamp", expression: pane + "let read: \(prefix)Lamp? = pane.lamp; ", holders: lampHolders)
				if draw.userOwner != nil {
					probe("the pane", "user", expression: pane + "let read: \(prefix)User? = pane.user; ", holders: userHolders)
				}
			}
			if draw.posterOwner == type {
				probe("the print", "lamp", expression: "guard let print = \(name).poster as? \(prefix)Print else { return \"nil\" }; let read: \(prefix)Lamp? = print.lamp; ", holders: lampHolders)
			}
		}
		return probes
	}

	// MARK: Private

	/// How many instances the walk goes through: at least three rounds.
	private static let longestWalk = 12

	/// The declarations of the library, or, for `inOneModule`, the same without a library type, and of the app.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> (library: [String], app: [String]) {
		let prefix = draw.typePrefix
		var random = GraphFuzzerRandomNumberGenerator(seed: draw.orderSeed)
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			var properties = properties
			for index in properties.indices.dropFirst().reversed() {
				properties.swapAt(index, random.integer(in: 0...index))
			}
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		let lamp = GraphFuzzerDrawnType.Property.instantiated("lamp", "\(prefix)Lamp")
		let readLamp = GraphFuzzerDrawnType.Property.receivedOnlyIfAvailable("lamp", "\(prefix)Lamp?")
		let window = "\(prefix)Window"
		let fulfilledByType = "@Instantiated(fulfilledByType: \"\(window)\")"
		let windowProperty: GraphFuzzerDrawnType.Property = switch draw.windowForm {
		case .required: .instantiated("window", "any \(window)")
		case .onlyIfAvailable: .instantiatedOnlyIfAvailable("window", "(any \(window))?")
		case .lazy: .instantiated("window", "LazilyInstantiated<any \(window)>")
		case .builder: GraphFuzzerDrawnType.Property(attribute: fulfilledByType, label: "windowBuilder", type: "ErasedInstantiator<(), any \(window)>")
		case .sendableBuilder: GraphFuzzerDrawnType.Property(attribute: fulfilledByType, label: "windowBuilder", type: "SendableErasedInstantiator<(), any \(window)>")
		}
		func wayType(_ wayType: WayType) -> String {
			let (next, form) = draw.next(after: wayType)
			let nextType = "\(prefix)\(next.rawValue)"
			let step: GraphFuzzerDrawnType.Property = switch form {
			case .value: .instantiated(next.label, nextType)
			case .lazy: .instantiated(next.label, "LazilyInstantiated<\(nextType)>")
			case .builder: .instantiated("\(next.label)Builder", "Instantiator<\(nextType)>")
			case .sendableBuilder: .instantiated("\(next.label)Builder", "SendableInstantiator<\(nextType)>")
			}
			let properties = [
				step,
				draw.makesLamp(wayType) ? lamp : draw.lampReceivers.contains(wayType) ? readLamp : nil,
				draw.windowOwner == wayType ? windowProperty : nil,
				draw.posterOwner == wayType ? .instantiatedOnlyIfAvailable("poster", "(any \(prefix)Poster)?") : nil,
				draw.userOwner == wayType ? .forwarded("user", "\(prefix)User") : nil,
			].compactMap(\.self)
			return type(wayType.rawValue, wayType == .house && !inOneModule ? .library : .plain, properties)
		}
		let library = ["public protocol \(window): Sendable {}", "public protocol \(prefix)Poster: Sendable {}", type("Lamp"), "public final class \(prefix)User: Sendable {\n    public init() {}\n}\n"]
			+ WayType.allCases.filter { $0 != .hall || draw.hasHall }.map(wayType)
		let app = [
			type("Pane", fulfilling: "Window", [draw.paneRequiresLamp ? .received("lamp", "\(prefix)Lamp") : readLamp] + (draw.userOwner == nil ? [] : [.receivedOnlyIfAvailable("user", "\(prefix)User?")])),
			draw.hasPoster ? type("Print", fulfilling: "Poster", [readLamp]) : nil,
			type("Root", .root, [.instantiated("house", "\(prefix)House")] + (draw.lampMakers.contains(.root) ? [lamp] : [])),
		].compactMap(\.self)
		return (library, app)
	}
}
