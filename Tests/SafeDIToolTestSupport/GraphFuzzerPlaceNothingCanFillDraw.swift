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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place that SafeDI 2.4.6 never asked for, beneath a library type
/// that fills another library type’s place and is filled itself, where the app’s type for it reads what no builder is handed:
/// the shape of a fault where SafeDI refused an app that the release before it built.
///
/// `Plans`’ seam `Block` builds a `Home`, which `Houses`’ seam `House` fulfills, whose `Den` `Rooms`’ seam `Room` fulfills.
/// `Streets`’ seam `Street` calls `Block` and sees both. A `Room` holds two windows built only if available, which `App`’s
/// panes fulfill; each pane reads the `Lamp` that `Block`’s tree holds, or nothing. In some,
/// `Street` holds a second library type of `Plans`, `Field`, whose `Stable` `Houses`’ seam `Barn` fulfills, and the `Barn` has
/// a `Den` as well. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether each window of a room is built, and with whose lamp, and whether a place of the `House`
/// itself is, which SafeDI 2.4.6 asked for.
///
/// The axes of the shape matrix the draw draws:
/// - Where the lamp comes from: drawn (`MakerOfLamp`).
/// - How the `House` holds its `Room`: drawn (`DenForm`).
/// - Which windows read the lamp: drawn, so one builder gives `nil` and a pane.
/// - Two parents of the `Room`: drawn (`Barn`). The second hands its panes a lamp or hides it, whichever the first does.
/// - Whether the `House` has a place of its own: drawn (`houseHasYard`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required window: SafeDI refuses it, which `SafeDIToolLibraryPlaceNothingCanFillTests` tests.
/// - A window in a wrapper: a wrapper is never built only if available.
/// - A second parent that `Street` holds itself: SafeDI 2.4.6 asked for the windows there, so SafeDI refuses an app that can’t
///   fill them, as `SafeDIToolLibraryPlaceNothingCanFillTests` tests with a `Room` that `Street` calls.
/// - A `Room` that builds a `House` again: `SafeDIToolLibraryPlaceNothingCanFillTests` tests it.
/// - A place in a loop of screens that open each other: `GraphFuzzerPlaceNobodyFillsDraw`.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceNothingCanFillDraw {
	/// "NoFillPl" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F46696C6C506C

	/// Where the `Lamp` that a pane reads comes from.
	enum MakerOfLamp: CaseIterable, Equatable {
		case house
		/// `Block`, which a `House` receives it from.
		case block
		/// `House` forwards it.
		case forwarded
	}

	/// How a `House` holds its `Room`.
	enum DenForm: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// The `Room`’s second parent.
	enum Barn: CaseIterable, Equatable {
		case none
		/// `Barn` builds a lamp, which it hides from its panes as a `House` does.
		case buildsLamp
		/// `Barn` forwards the lamp.
		case forwardsLamp
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let makerOfLamp: MakerOfLamp
		let denForm: DenForm
		/// Whether each window’s pane reads the lamp.
		let paneReadsLamp: [Bool]
		let houseHasYard: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		let barn: Barn

		/// Whether the call of `Room` can hand its panes the lamp: a `House` hands on what it forwards, but not from a `@Sendable`
		/// function, since nothing shows that the lamp is `Sendable`.
		var roomIsHandedLamp: Bool {
			makerOfLamp == .forwarded && denForm != .sendableInstantiator
		}

		/// Whether each `Room` of the app can hand its panes the lamp. Otherwise a window would be `nil`, although one module hands the pane
		/// its parent’s lamp and builds it, so SafeDI refuses the app.
		var everyRoomIsHandedLamp: Bool {
			roomIsHandedLamp && barn != .buildsLamp
		}

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			makerOfLamp: random.element(of: MakerOfLamp.allCases),
			denForm: random.element(of: DenForm.allCases),
			paneReadsLamp: random.element(of: [[true, true], [true, false], [false, true]]),
			houseHasYard: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			barn: random.element(of: Barn.allCases),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place nothing can fill seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func onlyIfAvailable(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: "(any \(prefix)\(type))?")
		}
		func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling fulfilledType: String? = nil, members: [Member] = []) -> String {
			let arguments = (isRoot ? ["isRoot: true"] : [])
				+ (isLibraryType ? ["generateDependencyTree: true"] : [])
				+ (fulfilledType.map { ["fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]"] } ?? [])
			return Self.declaration(
				of: prefix + type,
				macro: "@Instantiable" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
				conformances: fulfilledType.map { ", \(prefix)\($0)" } ?? "",
				members: draw.isReversed ? members.reversed() : members,
			)
		}
		let lamp = "\(prefix)Lamp"
		let receivedLamp = Member(attribute: "@Received", label: "lamp", type: lamp)
		let forwardedLamp = Member(attribute: "@Forwarded", label: "lamp", type: lamp)
		let lampOfHouse = switch draw.makerOfLamp {
		case .house: instantiated("lamp", lamp)
		case .block: receivedLamp
		case .forwarded: forwardedLamp
		}
		let den = switch draw.denForm {
		case .value: instantiated("den", "any \(prefix)Den")
		case .instantiator: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "den", type: "ErasedInstantiator<(), any \(prefix)Den>")
		case .sendableInstantiator: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "den", type: "SendableErasedInstantiator<(), any \(prefix)Den>")
		}
		let home = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\")", label: "home", type: "ErasedInstantiator<\(draw.makerOfLamp == .forwarded ? lamp : "()"), any \(prefix)Home>")
		let windows = draw.paneReadsLamp.indices.map { onlyIfAvailable("window\($0)", "Window\($0)") }
		let plans = [
			"import SafeDI\n",
			(["Home", "Den", "Yard"] + (draw.barn == .none ? [] : ["Stable"]) + draw.paneReadsLamp.indices.map { "Window\($0)" }).map { "public protocol \(prefix)\($0): Sendable {}\n" }.joined(),
			declaration(of: "Lamp"),
			declaration(of: "Block", isLibraryType: true, members: (draw.makerOfLamp == .block ? [instantiated("lamp", lamp)] : []) + [home]),
		] + (draw.barn == .none ? [] : [
			declaration(of: "Field", isLibraryType: true, members: [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Barn\")", label: "stable", type: "ErasedInstantiator<\(draw.barn == .forwardsLamp ? lamp : "()"), any \(prefix)Stable>"),
			]),
		])
		let houses = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "House", isLibraryType: true, fulfilling: "Home", members: [lampOfHouse, den] + (draw.houseHasYard ? [onlyIfAvailable("yard", "Yard")] : [])),
		] + (draw.barn == .none ? [] : [
			declaration(of: "Barn", isLibraryType: true, fulfilling: "Stable", members: [draw.barn == .forwardsLamp ? forwardedLamp : instantiated("lamp", lamp), den]),
		])
		let rooms = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "Room", isLibraryType: true, fulfilling: "Den", members: windows),
		]
		let streets = [
			"import Houses\nimport Plans\nimport Rooms\nimport SafeDI\n",
			declaration(of: "Street", isLibraryType: true, members: [instantiated("block", "\(prefix)Block")] + (draw.barn == .none ? [] : [instantiated("field", "\(prefix)Field")])),
		]
		let app = [
			"import Houses\nimport Plans\nimport Rooms\nimport SafeDI\nimport Streets\n",
			declaration(of: "Fence", fulfilling: "Yard"),
			declaration(of: "Root", isRoot: true, members: [instantiated("street", "\(prefix)Street")]),
		] + draw.paneReadsLamp.enumerated().map { index, readsLamp in
			declaration(of: "Pane\(index)", fulfilling: "Window\(index)", members: readsLamp ? [receivedLamp] : [])
		}
		return [
			("Plans", plans, []),
			("Houses", houses, ["Plans"]),
			("Rooms", rooms, ["Plans"]),
			("Streets", streets, ["Plans", "Houses", "Rooms"]),
			("App", app, ["Plans", "Houses", "Rooms", "Streets"]),
		].map { name, declarations, dependencies in
			ModuleFixture(
				name: name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(name).swift": declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: whether each window of a room is built, and with whose lamp, and whether the house’s own
	/// place is.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let house = "(\(prefix)Root().street.block.home.instantiate(\(draw.makerOfLamp == .forwarded ? "\(prefix)Lamp()" : "")) as! \(prefix)House)"
		func windows(of name: String, _ parent: String, isHandedLamp: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
			let room = "(parent.den\(draw.denForm == .value ? "" : ".instantiate()") as! \(prefix)Room)"
			return draw.paneReadsLamp.enumerated().map { index, readsLamp in
				let whatIsBuilt = readsLamp
					? "\(room).window\(index).map { ($0 as! \(prefix)Pane\(index)).lamp === parent.lamp ? \"its parent’s lamp\" : \"another lamp\" } ?? \"no window\""
					: "\(room).window\(index) == nil ? \"no window\" : \"a window\""
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "window \(index) of the \(name)",
					expression: "{ let parent = \(parent); return \(whatIsBuilt) }()",
					expected: !readsLamp ? "a window" : isHandedLamp ? "its parent’s lamp" : "no window",
				)
			}
		}
		let windowsOfBarn = switch draw.barn {
		case .none: [GraphFuzzerTemplateDraw.ProbePath]()
		case .buildsLamp: windows(of: "barn", "(\(prefix)Root().street.field.stable.instantiate() as! \(prefix)Barn)", isHandedLamp: false)
		case .forwardsLamp: windows(of: "barn", "(\(prefix)Root().street.field.stable.instantiate(\(prefix)Lamp()) as! \(prefix)Barn)", isHandedLamp: draw.denForm != .sendableInstantiator)
		}
		return windows(of: "house", house, isHandedLamp: draw.roomIsHandedLamp)
			+ windowsOfBarn
			+ (draw.houseHasYard ? [GraphFuzzerTemplateDraw.ProbePath(name: "yard", expression: "\(house).yard == nil ? \"no yard\" : \"a yard\"", expected: "a yard")] : [])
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

/// The draw’s second shape: towns in a ring whose places stay `nil`, beside library types that build one of them.
///
/// Each `Town` is a library type that builds two streets, which lead to a room with a window as in the first shape. The pane that
/// fills a window reads the lamp of the town’s other house, which its place isn’t handed, and builds the next `Town` again. `Square`,
/// a library type of the app’s module, builds a `Street` and a `Town`, and reaches the panes only as the protocols that they fulfill.
/// What its initializer asks for can’t depend on a library type beside it that names a pane, on the number of tasks, or on both.
///
/// The axes of the shape matrix that this shape draws: the towns of the ring, library types on another way round it, which street
/// `Square` builds, which pane the neighbor names, the number of tasks, the declaration order and the integration. What it leaves
/// out: values, which the comparison of `Square`’s code with itself doesn’t need.
extension GraphFuzzerPlaceNothingCanFillDraw {
	/// "NilTowns" in ASCII.
	static let ringRandomSeedMask: UInt64 = 0x4E696C546F776E73

	/// One seed’s ring, before it is spelled as source.
	struct Ring: Equatable {
		let seed: UInt64
		let towns: Int
		/// The library types on another way from the first `Town` back to it, which hold no place.
		let quietTowns: Int
		/// The street that `Square` builds beside the first `Town`.
		let streetOfSquare: Int
		/// The pane that the neighbor of `Square` builds by its own name.
		let paneNamedByNeighbor: Int
		/// The tasks that work out the library types beside a single one.
		let taskCount: Int
		let isReversed: Bool
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func ring(seed: UInt64) -> Ring {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ ringRandomSeedMask)
		let towns = random.element(of: [1, 2, 3])
		let streets = Array(1...(2 * towns))
		return Ring(
			seed: seed,
			towns: towns,
			quietTowns: random.element(of: [0, 1, 2]),
			streetOfSquare: random.element(of: streets),
			paneNamedByNeighbor: random.element(of: streets),
			taskCount: random.element(of: [2, 3, 4]),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `ring`, each above those before it.
	/// - Parameters:
	///   - hasNeighbor: Whether a library type beside `Square` builds a pane by its own name.
	///   - hasRoot: Whether the last module is an app, which SafeDI refuses: the windows of its rooms would be `nil`, although one module
	///     hands each pane its lamp and builds them.
	static func modules(of ring: Ring, hasNeighbor: Bool, hasRoot: Bool) -> [ModuleFixture] {
		let prefix = ring.typePrefix
		let streets = 1...(2 * ring.towns)
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling fulfilledType: String? = nil, members: [Member] = []) -> String {
			let arguments = (isRoot ? ["isRoot: true"] : [])
				+ (isLibraryType ? ["generateDependencyTree: true"] : [])
				+ (fulfilledType.map { ["fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]"] } ?? [])
			return Self.declaration(
				of: prefix + type,
				macro: "@Instantiable" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
				conformances: fulfilledType.map { ", \(prefix)\($0)" } ?? "",
				members: ring.isReversed ? members.reversed() : members,
			)
		}
		func town(_ index: Int) -> String {
			"Town\(index % ring.towns)"
		}
		func quietTown(_ index: Int) -> String {
			index == ring.quietTowns ? town(0) : "QuietTown\(index)"
		}
		let imports = "import Houses\nimport Plans\nimport Rooms\nimport SafeDI\nimport Streets\n"
		let plans = ["import SafeDI\n"] + streets.map { street in
			["Home", "Den", "Window"].map { "public protocol \(prefix)\($0)\(street): Sendable {}\n" }.joined()
				+ declaration(of: "Lamp\(street)")
				+ declaration(of: "Block\(street)", isLibraryType: true, members: [
					Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\(street)\")", label: "home", type: "ErasedInstantiator<(), any \(prefix)Home\(street)>"),
				])
		}
		let houses = ["import Plans\nimport SafeDI\n"] + streets.map { street in
			declaration(of: "House\(street)", isLibraryType: true, fulfilling: "Home\(street)", members: [instantiated("lamp\(street)", "\(prefix)Lamp\(street)"), instantiated("den", "any \(prefix)Den\(street)")])
		}
		let rooms = ["import Plans\nimport SafeDI\n"] + streets.map { street in
			declaration(of: "Room\(street)", isLibraryType: true, fulfilling: "Den\(street)", members: [
				Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window\(street))?"),
			])
		}
		let streetsOfTowns = ["import Houses\nimport Plans\nimport Rooms\nimport SafeDI\n"] + streets.map { street in
			declaration(of: "Street\(street)", isLibraryType: true, members: [instantiated("block", "\(prefix)Block\(street)")])
		}
		let panes = streets.map { street in
			let lampOfNeighbor = street.isMultiple(of: 2) ? street - 1 : street + 1
			return declaration(of: "Pane\(street)", fulfilling: "Window\(street)", members: [
				Member(attribute: "@Received", label: "lamp\(lampOfNeighbor)", type: "\(prefix)Lamp\(lampOfNeighbor)"),
				instantiated("townBuilder", "Instantiator<\(prefix)\(town((street + 1) / 2))>"),
			])
		}
		let towns = (0..<ring.towns).map { index in
			let wayBesides = index == 0 && ring.quietTowns > 0 ? [instantiated("quietBuilder", "Instantiator<\(prefix)\(quietTown(0))>")] : []
			return declaration(of: town(index), isLibraryType: true, members: [2 * index + 1, 2 * index + 2].map { instantiated("street\($0)", "\(prefix)Street\($0)") } + wayBesides)
		} + (0..<ring.quietTowns).map { index in
			declaration(of: quietTown(index), isLibraryType: true, members: [instantiated("nextBuilder", "Instantiator<\(prefix)\(quietTown(index + 1))>")])
		}
		let firstTown = instantiated("town", "\(prefix)\(town(0))")
		let square = declaration(of: "Square", isLibraryType: true, members: [instantiated("street", "\(prefix)Street\(ring.streetOfSquare)"), firstTown])
		let neighbor = declaration(of: "Neighbor", isLibraryType: true, members: [instantiated("pane", "\(prefix)Pane\(ring.paneNamedByNeighbor)"), firstTown])
		var membersOfRoot = streets.map { instantiated("lamp\($0)", "\(prefix)Lamp\($0)") }
		membersOfRoot.append(instantiated("square", "\(prefix)Square"))
		if hasNeighbor {
			membersOfRoot.append(instantiated("neighbor", "\(prefix)Neighbor"))
		}
		let root = declaration(of: "Root", isRoot: true, members: membersOfRoot)
		let app: [String] = [imports] + panes + towns + [square] + (hasNeighbor ? [neighbor] : []) + (hasRoot ? [root] : [])
		let modules: [(name: String, declarations: [String], dependencies: [String])] = [
			("Plans", plans, []),
			("Houses", houses, ["Plans"]),
			("Rooms", rooms, ["Plans"]),
			("Streets", streetsOfTowns, ["Plans", "Houses", "Rooms"]),
			("App", app, ["Plans", "Houses", "Rooms", "Streets"]),
		]
		return modules.map { name, declarations, dependencies in
			ModuleFixture(
				name: name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(name).swift": declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}
}
