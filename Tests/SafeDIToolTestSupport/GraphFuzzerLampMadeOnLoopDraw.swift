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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type’s loop on which several types can make a `Lamp`
/// anew, the shapes of faults where a later round’s window silently got the lamp of an earlier round or `nil`.
///
/// `Doors`’ library types `Door` and `Gate` have the places `hall` and `latch`, which `Houses`’ `Passage` and `Bolt` fill.
/// `House`, `Houses`’ library type, opens a loop of `Houses`’ types that leads through `Door`, and some of them hold the place
/// `window`, which `App`’s `Pane` fills. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’
/// graphs into one batch.
///
/// What each probe reads: on a random walk from `House` along what the types hold, at each type with a window, whether its
/// `Pane` holds the lamp of the nearest type above that makes one. A graph passes only if every window of every walk does. What
/// SafeDI can’t hand a window it has to refuse, so a graph is right or refused, and never builds with another lamp.
///
/// The axes of the shape matrix the draw draws:
/// - What the loop looks like: drawn (`Shape`), each case a fault’s.
/// - Which types make a lamp: drawn, but where the shape needs one.
/// - How each type holds the next: drawn (`Form`), by value, through a builder or a lazy value and their `Sendable` twins.
/// - Which types of the loop `House` opens: drawn, one of the shape’s or several.
/// - How the place is held: drawn, a value, required or only if available, a lazy value or a builder.
/// - Whether the pane reads the lamp: each way for each shape (`Reading`).
/// - Declaration order: drawn for each type by itself, as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - An actor on the loop: a walk would have to await it. `GraphFuzzerPlaceBeneathActorDraw` draws actors.
/// - A pane that receives the lamp under another label: `GraphFuzzerValueHandedOnDraw` draws renames.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLampMadeOnLoopDraw {
	/// "LampLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C616D704C6F6F70

	/// What the loop looks like.
	enum Shape: CaseIterable, Equatable {
		/// `Room`, or the `Attic` beside the way from it to the place of `Yard`, makes a lamp.
		case makesLampBesideTheWay
		/// `Attic` stands on no way that leads round to `Porch`’s place once, but the way back hands it an earlier round’s level.
		case handsEarlierRoundBackBesideTheWay
		/// `Shelf` and `Drawer`, one beneath the other, both make a lamp, and both call `Door` again.
		case makesLampTwiceOnTheWay
		/// `Corner`, which `Room` opens, receives the lamp and opens itself again.
		case takesLampForLoopOfItsOwn
		/// Two `Cellar`s stand between `Passage` and `Room`, and pass its level along.
		case passesLevelAlong
		/// The loop leads through the places of two library types.
		case leadsThroughTwoLibraries
		/// `Door` hands its place a lamp of its own.
		case handsPlaceLampOfLibraryType
	}

	/// How a type holds another.
	enum Form: String, CaseIterable, Equatable {
		case value = ""
		case instantiator = "Instantiator"
		case sendableInstantiator = "SendableInstantiator"
		case lazy = "LazilyInstantiated"
		case sendableLazy = "SendableLazilyInstantiated"

		/// What opens a property of this form.
		var opening: String {
			switch self {
			case .value: ""
			case .instantiator, .sendableInstantiator: ".instantiate()"
			case .lazy, .sendableLazy: ".instance"
			}
		}

		func holding(_ type: String) -> String {
			self == .value ? type : "\(rawValue)<\(type)>"
		}
	}

	/// How a window is held.
	enum WindowForm: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case lazy
		case instantiator
	}

	/// How the pane reads the lamp.
	enum Reading: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case none
	}

	/// What a type holds.
	enum Member: Equatable {
		case lamp
		case receivedLamp(isOnlyIfAvailable: Bool)
		case window
		/// The place of a library type, and the type that fills it.
		case place(label: String, fulfilling: String, filler: String)
		case type(label: String, name: String, form: Form)
	}

	/// A type of `Doors` or `Houses`, its name without the seed’s prefix.
	struct DrawnType: Equatable {
		let name: String
		var filling: String?
		var isLibraryType = false
		/// In the order in which the type declares them.
		let members: [Member]
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		let windowForm: WindowForm
		let reading: Reading
		let doors: [DrawnType]
		let houses: [DrawnType]
		/// The walks that the probes take from `House`, each the positions among a type’s ways on, taken round again where a type has fewer.
		let walks: [[Int]]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	/// The draw of `seed`, whose shape and reading follow from it, so that every seven seeds hold each shape.
	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let shape = Shape.allCases[Int(seed % UInt64(Shape.allCases.count))]
		let windowForm = random.element(of: WindowForm.allCases + [.required, .onlyIfAvailable])
		// Among any five seeds in a row of one shape, each reading comes up.
		let readings = Reading.allCases + [.onlyIfAvailable, .onlyIfAvailable]
		let reading = readings[Int(seed / UInt64(Shape.allCases.count) % UInt64(readings.count))]

		func opened(_ name: String, through forms: [Form]) -> Member {
			.type(label: name.lowercased(), name: name, form: random.element(of: forms))
		}
		let builders = [Form.instantiator, .sendableInstantiator]
		func builder(_ name: String) -> Member {
			opened(name, through: builders)
		}
		func held(_ name: String) -> Member {
			opened(name, through: builders + builders + Form.allCases)
		}
		func perhaps(_ member: Member, percent: Int = 35) -> [Member] {
			random.percentChance(percent) ? [member] : []
		}
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, members: random.percentChance(50) ? members.reversed() : members)
		}

		let hall = Member.place(label: "hall", fulfilling: "Hall", filler: "Passage")
		let latch = Member.place(label: "latch", fulfilling: "Latch", filler: "Bolt")
		var gates = [DrawnType]()
		let doorsLamp: [Member]
		let loop: [DrawnType]
		let openedByHouse: [Member]
		switch shape {
		case .makesLampBesideTheWay:
			doorsLamp = []
			loop = [
				type("Yard", [.window, held("Room")]),
				type("Room", [held("Yard"), held("Attic")] + perhaps(.lamp, percent: 50)),
				type("Attic", [held("Yard"), builder("Door")] + perhaps(.lamp, percent: 50)),
				type("Passage", filling: "Hall", [held("Room")]),
			]
			openedByHouse = [held("Room")]
		case .handsEarlierRoundBackBesideTheWay:
			doorsLamp = perhaps(.lamp, percent: 50)
			loop = [
				type("Porch", [held("Attic"), .window]),
				type("Attic", [held("Yard"), builder("Door")] + perhaps(.lamp)),
				type("Passage", filling: "Hall", [held("Attic")] + perhaps(.lamp)),
				type("Yard", [held("Porch")] + perhaps(.lamp)),
			]
			openedByHouse = [held("Yard"), held("Porch")]
		case .makesLampTwiceOnTheWay:
			doorsLamp = []
			loop = [
				type("Passage", filling: "Hall", [held("Shelf"), .window]),
				type("Shelf", [.lamp, held("Drawer"), builder("Door")]),
				type("Drawer", [.lamp, builder("Door")]),
			]
			openedByHouse = [held("Door")]
		case .takesLampForLoopOfItsOwn:
			doorsLamp = []
			loop = [
				type("Room", [builder("Door"), builder("Corner"), .window] + perhaps(.lamp)),
				type("Corner", [.receivedLamp(isOnlyIfAvailable: random.percentChance(70)), builder("Corner"), held("Room")]),
				type("Passage", filling: "Hall", [held("Room")] + perhaps(.lamp)),
			]
			openedByHouse = [held("Room"), builder("Corner")]
		case .passesLevelAlong:
			doorsLamp = []
			loop = [
				type("Room", [.window, builder("Door")]),
				type("Passage", filling: "Hall", [held("Cellar")] + perhaps(.lamp) + perhaps(.window)),
				type("Cellar", [held("Vault")] + perhaps(.lamp) + perhaps(.window)),
				type("Vault", [held("Room")] + perhaps(.lamp) + perhaps(.window)),
			]
			openedByHouse = [held("Room")]
		case .leadsThroughTwoLibraries:
			doorsLamp = []
			gates = [type("Gate", isLibraryType: true, [latch])]
			loop = [
				type("Room", [builder("Door"), builder("Gate"), .window] + perhaps(.lamp)),
				type("Passage", filling: "Hall", [held("Attic")] + perhaps(.lamp)),
				type("Bolt", filling: "Latch", [held("Room")] + perhaps(.lamp) + perhaps(.window)),
				type("Attic", [held("Room"), builder("Door")] + perhaps(.lamp) + perhaps(.window)),
			]
			openedByHouse = [held("Room"), held("Attic"), builder("Door")]
		case .handsPlaceLampOfLibraryType:
			doorsLamp = [.lamp]
			loop = [
				type("Room", [builder("Door"), .window]),
				type("Passage", filling: "Hall", [held("Room")] + perhaps(.window)),
			]
			openedByHouse = [held("Room")]
		}
		// `House` opens the shape’s first type at least.
		let othersOpened = openedByHouse.dropFirst().filter { _ in random.percentChance(50) }
		// A pane that requires the lamp needs one in the first round too.
		let housesLamp = reading == .required ? [Member.lamp] : perhaps(.lamp, percent: 60)
		return Draw(
			seed: seed,
			shape: shape,
			windowForm: windowForm,
			reading: reading,
			doors: [type("Door", isLibraryType: true, [hall] + doorsLamp)] + gates,
			houses: loop + [type("House", isLibraryType: true, openedByHouse.prefix(1) + othersOpened + housesLamp)],
			walks: (0..<walkCount).map { _ in (0..<stepsOfWalk).map { _ in random.integer(in: 0...5) } },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lamp made on loop seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Doors`, `Houses` and `App`, each above those before it, all in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let doors = ["Hall", "Latch"].map { "public protocol \(prefix)\($0): Sendable {}\n" } + ([DrawnType(name: "Lamp", members: [])] + draw.doors).map { declaration(of: $0, in: draw) }
		let houses = ["public protocol \(prefix)Window: Sendable {}\n"] + draw.houses.map { declaration(of: $0, in: draw) }
		let lampOfPane: [Member] = switch draw.reading {
		case .required: [.receivedLamp(isOnlyIfAvailable: false)]
		case .onlyIfAvailable: [.receivedLamp(isOnlyIfAvailable: true)]
		case .none: []
		}
		let app = [
			declaration(of: DrawnType(name: "Pane", filling: "Window", members: lampOfPane), in: draw),
			declaration(of: DrawnType(name: "Root", members: [.type(label: "house", name: "House", form: .value)]), isRoot: true, in: draw),
		]
		let names = ["Doors", "Houses", "App"]
		return zip(names, [doors, houses, app]).enumerated().map { index, module in
			let dependencies = Array(names.prefix(index))
			return ModuleFixture(
				name: module.0,
				packageName: "town",
				swiftFileContentByFilePath: ["\(module.0).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" } + [""] + module.1).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: a walk each, whose every window is read.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let membersByType = Dictionary(uniqueKeysWithValues: (draw.doors + draw.houses).map { ($0.name, $0.members) })
		let window = switch draw.windowForm {
		case .required, .onlyIfAvailable: "window"
		case .lazy: "window.instance"
		case .instantiator: "window.instantiate()"
		}
		return draw.walks.enumerated().map { number, walk in
			var statements = ["var reads = [String]()", "let node0 = root.house"]
			var expected = [String]()
			var nearestLamp = "nil"
			var type = "House"
			for (index, way) in walk.enumerated() {
				let members = membersByType[type] ?? []
				if members.contains(.lamp) {
					nearestLamp = "node\(index).lamp"
				}
				if members.contains(.window) {
					statements.append("let pane\(index) = Optional(node\(index).\(window)) as Any as? \(prefix)Pane")
					switch draw.reading {
					case .required, .onlyIfAvailable:
						statements.append("reads.append(pane\(index) == nil ? \"no window\" : pane\(index)!.lamp === \(nearestLamp) ? \"its lamp\" : \"another lamp\")")
						expected.append("its lamp")
					case .none:
						statements.append("reads.append(pane\(index) == nil ? \"no window\" : \"a window\")")
						expected.append("a window")
					}
				}
				let ways = members.compactMap { member -> (type: String, expression: String)? in
					switch member {
					case let .type(label, name, form):
						(name, "node\(index).\(label)\(form.opening)")
					case let .place(label, _, filler):
						(filler, "node\(index).\(label) as! \(prefix)\(filler)")
					case .lamp, .receivedLamp, .window:
						nil
					}
				}
				let next = ways[way % ways.count]
				statements.append("let node\(index + 1) = \(next.expression)")
				type = next.type
			}
			statements += ["_ = node\(walk.count)", "return reads.joined(separator: \", \")"]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "windows of walk \(number)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: expected.joined(separator: ", "),
			)
		}
	}

	// MARK: Private

	private static let walkCount = 6
	private static let stepsOfWalk = 24

	private static func declaration(of type: DrawnType, isRoot: Bool = false, in draw: Draw) -> String {
		let prefix = draw.typePrefix
		let properties = type.members.map { member -> (attribute: String, label: String, type: String) in
			switch member {
			case .lamp:
				("@Instantiated", "lamp", "\(prefix)Lamp")
			case let .receivedLamp(isOnlyIfAvailable):
				isOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?") : ("@Received", "lamp", "\(prefix)Lamp")
			case .window:
				switch draw.windowForm {
				case .required: ("@Instantiated", "window", "any \(prefix)Window")
				case .onlyIfAvailable: ("@Instantiated(onlyIfAvailable: true)", "window", "(any \(prefix)Window)?")
				case .lazy: ("@Instantiated", "window", "LazilyInstantiated<any \(prefix)Window>")
				case .instantiator: ("@Instantiated(fulfilledByType: \"\(prefix)Pane\")", "window", "ErasedInstantiator<(), any \(prefix)Window>")
				}
			case let .place(label, fulfilling, _):
				("@Instantiated", label, "any \(prefix)\(fulfilling)")
			case let .type(label, name, form):
				("@Instantiated", label, form.holding(prefix + name))
			}
		}
		let arguments = (isRoot ? ["isRoot: true"] : [])
			+ (type.isLibraryType ? ["generateDependencyTree: true"] : [])
			+ (type.filling.map { ["fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]"] } ?? [])
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(prefix)\(type.name): Instantiable\(type.filling.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
