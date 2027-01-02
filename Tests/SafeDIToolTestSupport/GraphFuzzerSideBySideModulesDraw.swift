/// A draw from the template (`GraphFuzzerTemplateDraw`) of feature modules that stand side by side: each sees a base module
/// and none of the others, and a module above them all joins them. An app splits its features this way so that they build
/// apart from each other, so no library’s file can name a type that another one’s place is filled with.
///
/// `Base` declares a protocol for each feature’s room, its door, the protocol `Window` and the `Lamp`. `Feature1`, `Feature2`
/// and so on each declare a seam, the room, that fulfills its door and opens the next one, and the last opens the first again.
/// Drawn, a room opens a second door too, or opens the next one through a `Hall` of its module. One room has a `window`, which the app fills or leaves open. `Entry`, a seam of `Base` or of `Joined`, the module
/// above the features, opens the first door, and `App`’s `Root` builds `Entry`. Every type’s name starts with `M<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads, in each room on every way through the doors for `roundCount` rounds of the loop: the room’s `window`, the
/// `lamp` that the window and the room receive, and the `lamp` that a room makes. A lamp is the one that the nearest type
/// above makes.
///
/// The axes of the shape matrix the draw draws:
/// - Which modules the features see (`Layout`): every seed is judged side by side, where a feature sees no other one, stacked,
///   where each feature sees all the ones built before it, stacked without imports, where its file imports none of them, and
///   mixed, where it sees the drawn ones of those (`earlierFeaturesSeen`). Which end is built first is drawn: a feature sees the ones that it opens, or the ones that open it.
/// - How many features there are: drawn, two to four.
/// - The names of the rooms’ types, of the doors and of the labels: drawn, each on its own.
/// - How a room holds each door (`Builder`): drawn, one by one. A lazy one and one by value only lead to a later
///   room, since a loop needs a builder in it.
/// - The place: drawn (`Window`), none, optional and left open, optional and filled, or required, and in which room.
/// - The lamp: which room receives it, required or only if available, whether a room makes one, and whether `Root` does.
/// - What the app’s `Pane` reads: drawn (`Read`).
/// - Where `Entry` stands: drawn.
/// - Declaration order and build tool (`BuildTool`): both are drawn. The build tools differ in what a feature’s run is told of
///   the modules that it doesn’t import.
/// - Drawn in a third of the seeds (`Addition`): rooms that take a number at the call, rooms that are actors, a graph on the
///   main actor, a module `Middle` that sees only the first features and declares `Entry`, two rooms that open each other, one
///   way with a number and the other way with a `Sendable` builder, a second place, `Shade`, in one room or two, held lazily or
///   not, filled in `App` or in `Middle`, whose `Blind` may open a room again, halls, panes
///   and rooms that receive a number that another room took, a feature with two rooms, and rooms with a public mock, which only
///   has to compile.
///
/// Cells not drawn, each with its reason:
/// - The values in a public mock: the loops of `GraphFuzzerPublicMockCallInLoopDraw` read those across modules.
/// - One module: it has no file that has to describe another module’s types.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerSideBySideModulesDraw {
	/// "SideMods" in ASCII.
	static let randomSeedMask: UInt64 = 0x536964654D6F6473
	/// How many rounds of the loop the probe walks. A value that a library’s loop loses can be right for two rounds.
	static let roundCount = 4

	/// Which modules each feature sees beside `Base`.
	enum Layout: CaseIterable, Equatable {
		case sideBySide
		case stacked
		/// The modules of `stacked`, in which no feature’s file imports another feature: a room names its doors’ protocols, which
		/// `Base` declares, and no feature.
		case stackedWithoutImports
		case mixed
	}

	/// The build tool whose form the graph is generated in.
	enum BuildTool: CaseIterable, Equatable {
		/// The plugin’s run reads the source files of every module beneath.
		case swiftPackageManager
		/// The rule hands a run the module info of every module beneath, and says which of them the module imports.
		case bazel
		/// The script hands a run the module info of the modules that a project lists: the ones that the module imports, and for
		/// the app every one.
		case tuist
	}

	/// How a type holds a door.
	enum Builder: CaseIterable, Equatable {
		case erased
		case sendableErased
		case lazy
		case value
	}

	/// The place of one room.
	enum Window: CaseIterable, Equatable {
		case none
		case optionalAndOpen
		case optionalAndFilled
		case required
	}

	/// How a type receives the `lamp`.
	enum Read: CaseIterable, Equatable {
		case nothing
		case lamp
		case lampOnlyIfAvailable
	}

	/// A door that a room opens, by the number of the room it leads to.
	struct Door: Equatable {
		let destination: Int
		let builder: Builder
	}

	/// One feature’s room.
	struct Room: Equatable {
		/// The room’s own type, the protocol it fulfills, and the label under which another room holds a way to it. SafeDI goes
		/// through types and labels in the order of their names, so each is drawn on its own.
		let typeName: String
		let doorName: String
		let label: String
		var doors: [Door]
		/// Whether the room opens its first door through a `Hall`.
		let hasHall: Bool
		let makesLamp: Bool
		let read: Read
	}

	/// What a third of the seeds have beside the shapes that every seed draws.
	struct Addition: Equatable {
		/// The rooms that take a `number` from the type that opens them. Only a builder can hand it over.
		let roomsWithNumber: Set<Int>
		let actorRooms: Set<Int>
		let isOnMainActor: Bool
		/// The rooms with the place `shade`, optional unless it is lazy, and whether a type fills it.
		let shadeRooms: Set<Int>
		let shadeIsFilled: Bool
		/// Whether the places are filled and hold a `LazilyInstantiated` shade, which SafeDI takes only as a required one.
		let shadeIsLazy: Bool
		/// The room that the `Blind`, which fills the places, opens with a builder of its own.
		let roomOpenedByBlind: Int?
		/// Whether `Middle` declares the `Blind`, and not `App`.
		let blindIsInMiddle: Bool
		/// How many features the module `Middle`, which declares `Entry`, sees. Without one there is no such module.
		let featuresSeenByMiddle: Int?
		/// Whether the app’s `Pane`, and the `Hall` of a room, receive the `number` of the room that builds them, if it has one.
		let paneReadsNumber: Bool
		let hallsReadNumber: Bool
		/// The rooms with a public mock. None is an actor: Swift 6 compiles no mock that hands an actor the builder a test passes.
		let mockedRooms: Set<Int>
		/// A room that takes no number and receives the nearest one above it, if there is any.
		let roomReadingNumber: Int?
		/// The room whose feature declares the next room too.
		let roomSharingFeature: Int?
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let rooms: [Room]
		let window: Window
		/// The number of the room with the `window`.
		let windowRoom: Int
		let paneRead: Read
		let rootMakesLamp: Bool
		let entryBuilder: Builder
		let entryIsInBase: Bool
		let isReversed: Bool
		let buildTool: BuildTool
		/// For each feature, in the order in which they are built, the places of the earlier ones that it sees in the mixed layout.
		let earlierFeaturesSeen: [[Int]]
		/// Whether the last room’s feature is built first, so that a feature sees the ones whose rooms its own opens, and not the
		/// ones whose rooms open its own.
		let isLastRoomBuiltFirst: Bool
		let addition: Addition?

		/// How the tests run the tool in the form of `buildTool`.
		var integration: MultiModuleIntegration {
			switch buildTool {
			case .swiftPackageManager: .swiftPackagePlugin
			case .bazel, .tuist: .moduleInfo
			}
		}

		/// The numbers of the rooms in the order in which their features are built.
		var roomsInBuildOrder: [Int] {
			isLastRoomBuiltFirst ? rooms.indices.reversed().map { $0 + 1 } : rooms.indices.map { $0 + 1 }
		}

		/// The rooms whose features the feature of `room` sees in `layout`.
		func roomsSeen(by room: Int, in layout: Layout) -> [Int] {
			let order = roomsInBuildOrder
			let place = isLastRoomBuiltFirst ? order.count - room : room - 1
			return switch layout {
			case .sideBySide: []
			case .stacked, .stackedWithoutImports: Array(order[..<place])
			case .mixed: earlierFeaturesSeen[place].map { order[$0] }
			}
		}

		func hasNumber(_ room: Int) -> Bool {
			addition?.roomsWithNumber.contains(room) ?? false
		}

		func isActor(_ room: Int) -> Bool {
			addition?.actorRooms.contains(room) ?? false
		}

		func hasShade(_ room: Int) -> Bool {
			addition?.shadeRooms.contains(room) ?? false
		}

		var paneReadsNumber: Bool {
			addition?.paneReadsNumber == true && hasNumber(windowRoom)
		}

		func hallReadsNumber(_ room: Int) -> Bool {
			addition?.hallsReadNumber == true && hasNumber(room)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let roomCount = random.element(of: [2, 3, 3, 4])
		let rootMakesLamp = random.percentChance(70)
		let maker = random.percentChance(20) ? random.element(of: Array(1...roomCount)) : nil
		let reader = random.element(of: Array(1...roomCount))
		// A required lamp needs one that is made on every way to it.
		let reads: [Read] = rootMakesLamp ? Read.allCases : [.nothing, .lampOnlyIfAvailable]
		func names(from candidates: [String]) -> [String] {
			var candidates = candidates
			return (1...roomCount).map { _ in
				let name = random.element(of: candidates)
				candidates.removeAll { $0 == name }
				return name
			}
		}
		let typeNames = names(from: ["Attic", "Den", "Kitchen", "Loft", "Pantry", "Study", "Workshop"])
		let doorNames = names(from: ["Arch", "Door", "Gate", "Latch", "Porch", "Stair", "Way"])
		let labels = names(from: ["ahead", "down", "inside", "left", "outside", "right", "yonder"])
		var rooms = [Room]()
		for number in 1...roomCount {
			func door(to destination: Int) -> Door {
				let builders: [Builder] = [.erased, .erased, .erased, .sendableErased]
				return Door(destination: destination, builder: random.element(of: destination > number ? builders + [.lazy, .value] : builders))
			}
			let next = number % roomCount + 1
			var doors = [door(to: next)]
			if random.percentChance(25) {
				let others = (1...roomCount).filter { $0 != next && $0 != number }
				if !others.isEmpty {
					doors.append(door(to: random.element(of: others)))
				}
			}
			rooms.append(Room(
				typeName: typeNames[number - 1],
				doorName: doorNames[number - 1],
				label: labels[number - 1],
				doors: doors,
				hasHall: random.percentChance(20),
				makesLamp: number == maker,
				read: number == reader && number != maker ? random.element(of: reads) : .nothing,
			))
		}
		let window: Window = random.element(of: [.none, .optionalAndOpen, .optionalAndOpen, .optionalAndFilled, .required])
		let windowRoom = random.element(of: Array(1...roomCount))
		let paneRead = random.element(of: reads)
		let drawnEntryBuilder: Builder = random.element(of: [.erased, .erased, .sendableErased, .lazy, .value])
		let entryIsInBase = random.percentChance(50)
		let isReversed = random.percentChance(50)
		let buildTool: BuildTool = random.element(of: [.swiftPackageManager, .bazel, .bazel, .tuist, .tuist])
		let earlierFeaturesSeen = (0..<roomCount).map { place in (0..<place).filter { _ in random.percentChance(50) } }
		let hasAddition = random.percentChance(33)
		// Two rooms that open each other: the first hands the second a number, and the second builds the first with a `Sendable`
		// builder.
		let numberedPair: (from: Int, to: Int)? = if hasAddition, random.percentChance(25) {
			{
				let first = random.element(of: Array(1...roomCount))
				return (first, first % roomCount + 1)
			}()
		} else {
			nil
		}
		if let numberedPair {
			for index in rooms.indices {
				var doors = rooms[index].doors.map { $0.destination == numberedPair.to ? Door(destination: $0.destination, builder: .erased) : $0 }
				if index + 1 == numberedPair.to {
					doors.removeAll { $0.destination == numberedPair.from }
					doors.append(Door(destination: numberedPair.from, builder: .sendableErased))
				}
				rooms[index].doors = doors
			}
		}
		let entryBuilder: Builder = numberedPair?.to == 1 ? .erased : drawnEntryBuilder
		let addition: Addition? = if hasAddition {
			{
				let doors = rooms.flatMap(\.doors) + [Door(destination: 1, builder: entryBuilder)]
				// A `Sendable` builder can’t call the initializer of a type on the main actor.
				let isOnMainActor = random.percentChance(30) && !doors.contains { $0.builder == .sendableErased }
				let roomsWithoutBuilder = Set(doors.filter { [.lazy, .value].contains($0.builder) }.map(\.destination))
				let roomsWithNumber = Set((1...roomCount).filter { !roomsWithoutBuilder.contains($0) && (random.percentChance(35) || $0 == numberedPair?.to) })
				let actorRooms: Set<Int> = isOnMainActor ? [] : Set((1...roomCount).filter { _ in random.percentChance(15) })
				let shadeRoom = random.percentChance(50) ? random.element(of: Array(1...roomCount)) : nil
				let shadeIsFilled = random.percentChance(50)
				let featuresSeenByMiddle = random.percentChance(40) ? random.element(of: Array(1...roomCount)) : nil
				let secondShadeRoom = random.percentChance(30) ? random.element(of: Array(1...roomCount)) : nil
				let hasFilledShade = shadeRoom != nil && shadeIsFilled
				return Addition(
					roomsWithNumber: roomsWithNumber,
					actorRooms: actorRooms,
					isOnMainActor: isOnMainActor,
					shadeRooms: shadeRoom.map { Set([$0, secondShadeRoom].compactMap(\.self)) } ?? [],
					shadeIsFilled: hasFilledShade,
					shadeIsLazy: random.percentChance(35) && hasFilledShade,
					roomOpenedByBlind: random.percentChance(50) && hasFilledShade ? random.element(of: Array(1...roomCount)) : nil,
					blindIsInMiddle: random.percentChance(50) && hasFilledShade && featuresSeenByMiddle != nil,
					featuresSeenByMiddle: featuresSeenByMiddle,
					paneReadsNumber: random.percentChance(70),
					hallsReadNumber: random.percentChance(70),
					mockedRooms: Set((1...roomCount).filter { random.percentChance(15) && !actorRooms.contains($0) }),
					roomReadingNumber: random.percentChance(50) && !roomsWithNumber.isEmpty ? (1...roomCount).first { !roomsWithNumber.contains($0) } : nil,
					roomSharingFeature: random.percentChance(25) && roomCount > 2 ? random.element(of: Array(1..<roomCount)) : nil,
				)
			}()
		} else {
			nil
		}
		return Draw(
			seed: seed,
			rooms: rooms,
			window: window,
			windowRoom: windowRoom,
			paneRead: paneRead,
			rootMakesLamp: rootMakesLamp,
			entryBuilder: entryBuilder,
			entryIsInBase: entryIsInBase && addition?.featuresSeenByMiddle == nil,
			isReversed: isReversed,
			buildTool: buildTool,
			earlierFeaturesSeen: earlierFeaturesSeen,
			isLastRoomBuiltFirst: random.percentChance(50),
			addition: addition,
		)
	}

	/// The graph of `draw` in `layout` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, layout: Layout) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "modules \(layout) seed \(draw.seed)",
			modules: modules(of: draw, layout: layout),
			integration: draw.integration,
			isToldOfModulesBeneath: draw.buildTool == .bazel,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw, layout: Layout) -> [ModuleFixture] {
		let prefix = "M\(draw.seed)_"
		func seam(fulfilling doorName: String? = nil, hasMock: Bool = false) -> String {
			"@Instantiable(generateDependencyTree: true\(doorName.map { ", fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]" } ?? "")\(hasMock ? ", generateMock: .public" : ""))"
		}
		func opened(_ door: Door) -> Member {
			let destination = draw.rooms[door.destination - 1]
			let argument = draw.hasNumber(door.destination) ? "Int" : "()"
			let (attribute, type) = switch door.builder {
			case .erased: ("@Instantiated(fulfilledByType: \"\(prefix)\(destination.typeName)\")", "ErasedInstantiator<\(argument), any \(prefix)\(destination.doorName)>")
			case .sendableErased: ("@Instantiated(fulfilledByType: \"\(prefix)\(destination.typeName)\")", "SendableErasedInstantiator<\(argument), any \(prefix)\(destination.doorName)>")
			case .lazy: ("@Instantiated", "LazilyInstantiated<any \(prefix)\(destination.doorName)>")
			case .value: ("@Instantiated", "any \(prefix)\(destination.doorName)")
			}
			return Member(attribute: attribute, label: destination.label, type: type)
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(prefix)\(type)")
		}
		func received(_ read: Read) -> [Member] {
			switch read {
			case .nothing: []
			case .lamp: [Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")]
			case .lampOnlyIfAvailable: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")]
			}
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, isActor: Bool = false, isIsolated: Bool = false, _ members: [Member] = []) -> String {
			let isolation = isIsolated && draw.addition?.isOnMainActor == true ? "@MainActor\n" : ""
			let ordered = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			\(isolation)public \(isActor ? "actor" : "final class") \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? "")\(isActor ? "" : ", @unchecked Sendable") {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func existential(_ name: String, isIsolated: Bool = false) -> String {
			"\(isIsolated && draw.addition?.isOnMainActor == true ? "@MainActor " : "")public protocol \(prefix)\(name): AnyObject, Sendable {}\n"
		}
		func module(_ name: String, _ content: [String], dependencies: [String], importsOnlyBase: Bool = false) -> ModuleFixture {
			let imports = ((importsOnlyBase ? ["Base"] : dependencies) + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		let receivedNumber = Member(attribute: "@Received", label: "number", type: "Int")
		let entry = declaration(of: "Entry", macro: seam(), isIsolated: true, [opened(Door(destination: 1, builder: draw.entryBuilder))])
		let rooms = draw.rooms.enumerated().map { index, room -> (content: [String], dependencies: [String]) in
			let number = index + 1
			let place: [Member] = if number == draw.windowRoom {
				switch draw.window {
				case .none: []
				case .optionalAndOpen, .optionalAndFilled: [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")]
				case .required: [Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")]
				}
			} else {
				[]
			}
			let shade = draw.hasShade(number) ? [draw.addition?.shadeIsLazy == true
				? Member(attribute: "@Instantiated", label: "shade", type: "LazilyInstantiated<any \(prefix)Shade>")
				: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "shade", type: "(any \(prefix)Shade)?")] : []
			let forwarded = if draw.hasNumber(number) {
				[Member(attribute: "@Forwarded", label: "number", type: "Int")]
			} else if draw.addition?.roomReadingNumber == number {
				[Member(attribute: "@Received(onlyIfAvailable: true)", label: "number", type: "Int?")]
			} else {
				[Member]()
			}
			let doors = room.doors.map(opened)
			let lamp = room.makesLamp ? [instantiated("lamp", "Lamp")] : received(room.read)
			let hall = room.hasHall ? [declaration(of: "Hall\(number)", isIsolated: true, (draw.hallReadsNumber(number) ? [receivedNumber] : []) + [doors[0]])] : []
			let ways = room.hasHall ? [instantiated("hall", "Hall\(number)")] + doors.dropFirst() : doors
			return (
				hall + [declaration(of: room.typeName, macro: seam(fulfilling: room.doorName, hasMock: draw.addition?.mockedRooms.contains(number) == true), conformance: room.doorName, isActor: draw.isActor(number), isIsolated: true, place + shade + lamp + forwarded + ways)],
				["Base"] + draw.roomsSeen(by: number, in: layout).map { "Feature\($0)" },
			)
		}
		let features = draw.roomsInBuildOrder.compactMap { number -> ModuleFixture? in
			let room = rooms[number - 1]
			guard let sharing = draw.addition?.roomSharingFeature else {
				return module("Feature\(number)", room.content, dependencies: room.dependencies, importsOnlyBase: layout == .stackedWithoutImports)
			}
			guard number != sharing + 1 else {
				return nil
			}
			// The feature of the room `sharing` declares the next room as well, so whoever sees one of them sees both.
			let isShared = number == sharing
			let seen = room.dependencies + (isShared ? rooms[sharing].dependencies : [])
			var dependencies = [String]()
			for dependency in seen.map({ $0 == "Feature\(sharing + 1)" ? "Feature\(sharing)" : $0 }) where dependency != "Feature\(number)" && !dependencies.contains(dependency) {
				dependencies.append(dependency)
			}
			return module("Feature\(number)", room.content + (isShared ? rooms[sharing].content : []), dependencies: dependencies, importsOnlyBase: layout == .stackedWithoutImports)
		}
		let pane = switch draw.window {
		case .none, .optionalAndOpen: [String]()
		case .optionalAndFilled, .required: [declaration(of: "Pane", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformance: "Window", received(draw.paneRead) + (draw.paneReadsNumber ? [receivedNumber] : []))]
		}
		let shades = draw.addition?.shadeRooms.isEmpty == false ? [existential("Shade")] : []
		let blind = if let addition = draw.addition, addition.shadeIsFilled {
			[declaration(
				of: "Blind",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Shade).self])",
				conformance: "Shade",
				isIsolated: addition.roomOpenedByBlind != nil,
				addition.roomOpenedByBlind.map { [opened(Door(destination: $0, builder: .erased))] } ?? [],
			)]
		} else {
			[String]()
		}
		let blindIsInMiddle = draw.addition?.blindIsInMiddle == true
		let base = draw.rooms.map { existential($0.doorName, isIsolated: true) } + [existential("Window")] + shades + [declaration(of: "Lamp")]
		let middle = draw.addition?.featuresSeenByMiddle.map { [module("Middle", (blindIsInMiddle ? blind : []) + [entry], dependencies: ["Base"] + features.prefix($0).map(\.name))] } ?? []
		let below = ["Base"] + (features + middle).map(\.name)
		let isHoused = draw.entryIsInBase || !middle.isEmpty
		return [module("Base", base + (draw.entryIsInBase ? [entry] : []), dependencies: [])] + features + middle + [
			module("Joined", [isHoused ? declaration(of: "House", macro: seam(), isIsolated: true, [instantiated("entry", "Entry")]) : entry], dependencies: below),
			module(
				"App",
				pane + (blindIsInMiddle ? [] : blind) + [declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isIsolated: true, (draw.rootMakesLamp ? [instantiated("lamp", "Lamp")] : []) + [isHoused ? instantiated("house", "House") : instantiated("entry", "Entry")])],
				dependencies: below + ["Joined"],
			),
		]
	}

	/// The probe of `draw`’s graph. It names the first way to a room that holds something else than the draw gives it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "M\(draw.seed)_"
		func open(_ door: Door, number: String) -> String {
			let label = draw.rooms[door.destination - 1].label
			return switch door.builder {
			case .erased, .sendableErased: "\(label).instantiate(\(draw.hasNumber(door.destination) ? number : ""))"
			case .lazy: "\(label).instance"
			case .value: label
			}
		}
		/// A check that `lamp`, read as `read`, is `nearest`, the lamp that the nearest type above made, if any.
		func check(_ read: Read, _ lamp: String, _ what: String) -> [String] {
			switch read {
			case .nothing: []
			case .lamp, .lampOnlyIfAvailable: ["if \(lamp) !== nearest { return \"another lamp in \(what) of \\(way)\" }"]
			}
		}
		let visits = draw.rooms.enumerated().map { index, room in
			let number = index + 1
			// Another module reads an actor’s stored values through a mirror, without waiting for the actor.
			let isActor = draw.isActor(number)
			func member(_ label: String, _ type: String) -> String {
				isActor ? "(Mirror(reflecting: room).descendant(\"\(label)\")! as! \(type))" : "room.\(label)"
			}
			let lamp = member("lamp", room.read == .lampOnlyIfAvailable ? "\(prefix)Lamp?" : "\(prefix)Lamp")
			var statements = room.makesLamp ? ["if \(lamp) === nearest { return \"no lamp of its own in \\(way)\" }", "let nearest: \(prefix)Lamp? = \(lamp)"] : check(room.read, lamp, "the room")
			if draw.hasNumber(number) {
				// The type that opened the room handed it the length of its own way, two characters shorter.
				statements.append("if \(member("number", "Int")) != way.count - 2 { return \"another number in \\(way)\" }")
			}
			if let addition = draw.addition, addition.roomReadingNumber == number {
				// The room at place `index` of a way is handed twice `index`, minus one.
				let givers = addition.roomsWithNumber.sorted().map { "\"\($0)\"" }.joined(separator: ", ")
				statements.append("if \(member("number", "Int?")) != way.split(separator: \" \").lastIndex(where: { [\(givers)].contains($0) }).map({ 2 * $0 - 1 }) { return \"another number from above in \\(way)\" }")
			}
			if room.hasHall, draw.hallReadsNumber(number) {
				statements.append("if \(member("hall", "\(prefix)Hall\(number)")).number != way.count - 2 { return \"another number in the hall of \\(way)\" }")
			}
			if let addition = draw.addition, draw.hasShade(number) {
				let shade = addition.shadeIsLazy
					? "\(member("shade", "LazilyInstantiated<any \(prefix)Shade>")).instance"
					: member("shade", "(any \(prefix)Shade)?")
				if addition.shadeIsFilled {
					statements.append("guard let blind = \(shade) as? \(prefix)Blind else { return \"no shade in \\(way)\" }")
					statements.append(addition.roomOpenedByBlind == nil ? "_ = blind" : "next.append((way + \" b\", nearest, blind))")
				} else {
					statements.append("if \(shade) != nil { return \"a shade in \\(way)\" }")
				}
			}
			if number == draw.windowRoom {
				let window = member("window", draw.window == .required ? "any \(prefix)Window" : "(any \(prefix)Window)?")
				switch draw.window {
				case .none:
					break
				case .optionalAndOpen:
					statements.append("if \(window) != nil { return \"a window in \\(way)\" }")
				case .optionalAndFilled, .required:
					statements.append("guard let pane = \(window) as? \(prefix)Pane else { return \"no window in \\(way)\" }")
					statements += draw.paneRead == .nothing ? ["_ = pane"] : check(draw.paneRead, "pane.lamp", "the window")
					if draw.paneReadsNumber {
						statements.append("if pane.number != way.count - 2 { return \"another number in the window of \\(way)\" }")
					}
				}
			}
			for (doorIndex, door) in room.doors.enumerated() {
				let isBehindHall = room.hasHall && doorIndex == 0
				let destination = draw.rooms[door.destination - 1]
				let argument = draw.hasNumber(door.destination) ? "Int" : "()"
				let type = switch door.builder {
				case .erased: "ErasedInstantiator<\(argument), any \(prefix)\(destination.doorName)>"
				case .sendableErased: "SendableErasedInstantiator<\(argument), any \(prefix)\(destination.doorName)>"
				case .lazy: "LazilyInstantiated<any \(prefix)\(destination.doorName)>"
				case .value: "any \(prefix)\(destination.doorName)"
				}
				let opened = open(door, number: "way.count")
				let way = if isBehindHall {
					"\(member("hall", "\(prefix)Hall\(number)")).\(opened)"
				} else {
					member(destination.label, type) + opened.dropFirst(destination.label.count)
				}
				statements.append("next.append((way + \" \(door.destination)\", nearest, \(way)))")
			}
			return "if let room = object as? \(prefix)\(room.typeName) { \(statements.joined(separator: "; ")); continue }"
		}
		let blindVisit = draw.addition?.roomOpenedByBlind.map { number in
			["if let blind = object as? \(prefix)Blind { next.append((way + \" \(number)\", nearest, blind.\(open(Door(destination: number, builder: .erased), number: "way.count")))); continue }"]
		} ?? []
		let entry = "root.\(draw.entryIsInBase || draw.addition?.featuresSeenByMiddle != nil ? "house." : "")entry.\(open(Door(destination: 1, builder: draw.entryBuilder), number: "-1"))"
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "every room",
			expression: "{ (root: \(prefix)Root) -> String in "
				+ "var rooms: [(String, \(prefix)Lamp?, AnyObject)] = [(\"1\", \(draw.rootMakesLamp ? "root.lamp" : "nil"), \(entry))]; "
				+ "for _ in 0..<\(roundCount * draw.rooms.count) { "
				+ "var next: [(String, \(prefix)Lamp?, AnyObject)] = []; "
				+ "for (way, nearest, object) in rooms { \((visits + blindVisit).joined(separator: "; ")); return \"no room at \\(way)\" }; "
				+ "rooms = next }; "
				+ "return \"as drawn\" }(\(prefix)Root())",
			expected: "as drawn",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
