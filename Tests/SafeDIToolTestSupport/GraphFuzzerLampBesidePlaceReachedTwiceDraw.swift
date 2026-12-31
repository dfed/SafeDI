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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place in a library’s loop that several ways lead to, some past a
/// type that makes a `Lamp` and some not: the shapes of a shop with two tabs that show one page, and of a player whose
/// artist’s page opens the player again.
///
/// `Halls` holds `Nook`, whose place `door` stands open, and its library type `Hall`, which leads to `Nook` itself, through
/// `Study` or through `Annex`, a library type of a module of its own (`Bases`, which then holds `Nook` too). `Doors`’ `OakDoor` fills the place, opens one of these library types
/// again and holds a place `handle` of its own, which `App`’s `BrassHandle` fills. `House` leads to the `Hall`, itself or through
/// the library types `Porch` and `Wing` of `Rooms`, each of which can hold a `Nook` beside it. Every type’s name starts with
/// `B<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// From `firstSeedOfFamilies` on, the seeds take turns between three more families of apps (`Family`), whose fills or library
/// types hold a `Sendable` builder on the way, which hands on no value of the type around it. The seeds from
/// `firstSeedOfLampOfCaller` on draw a fourth, and those from `firstSeedOfLevelMadeByRoot` on a fifth.
///
/// What each probe reads: on a random walk from `House` along what the types hold, whether each `BrassHandle` holds the lamp of
/// the nearest type above that makes one. What SafeDI can’t hand a handle it has to refuse, so a graph is right or refused, and
/// never builds with another lamp.
///
/// The axes of the shape matrix the draw draws:
/// - Which types make a lamp: drawn (`Makers`), and beside them each other type of the loop now and then.
/// - How each type holds the next: drawn (`Form`), by value or through a builder, `Sendable` or not.
/// - How the place is held: drawn, by value or through a builder, `Sendable` or not.
/// - What the fill opens again, once or twice, and whether through `Passage`: drawn.
/// - Whether a type stands between the fill and its own place: drawn (`Frame`).
/// - Whether the handle requires the lamp: drawn.
/// - Declaration order: drawn for each type by itself.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Lazy values on the ways, and places held only if available: `GraphFuzzerLampMadeOnLoopDraw` draws both.
/// - An actor on the loop: a walk would have to await it. `GraphFuzzerPlaceBeneathActorDraw` draws actors.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLampBesidePlaceReachedTwiceDraw {
	/// "TwoWays2" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F5761797332

	/// From this seed on, the seeds draw each of `Family.drawnInTurn`.
	static let firstSeedOfFamilies: UInt64 = 120

	/// From this seed on, each seed draws `Family.lampOfCaller`.
	static let firstSeedOfLampOfCaller: UInt64 = 180

	/// From this seed on, each seed draws `Family.levelMadeByRoot`.
	static let firstSeedOfLevelMadeByRoot: UInt64 = 210

	/// What the seeds from `firstSeedOfFamilies` on draw.
	enum Family: CaseIterable, Equatable {
		/// The library types `Hall`, which makes a lamp, `Room` and now and then `Porch` fill one another’s builders, a module each,
		/// and `House` opens the first, itself or through the library type `Lobby`, which knows none of them. What fills a `Room`’s place `door` opens a `Frame`, a library type of a module of its own,
		/// which holds the `handle` through a builder: a window that opens another library’s panel.
		case frameOfLibrary
		/// The library type `Hall` makes a lamp and opens, through what the app fills its builder `gate` with, the library type
		/// `Annex`, of whose two ways to the handle one makes a lamp of its own: guests who open a music screen.
		case twoWaysBehindGate
		/// The library types `Hall` and `Study` each hold the place `door` through a builder, and `Hall` holds a `Study`, which makes a
		/// lamp: a shop’s tab that opens a product’s page itself and through its list.
		case placeInTwoFunctions
		/// The library type `Hall` leads to the place through two builders, of which one opens a type that makes a lamp, and what the
		/// fill builds opens the `Hall` again. The library type `House` beside the fill takes the lamp of its caller for the other way:
		/// a feature that opens a library’s documents, and a shared folder’s.
		case lampOfCaller
		/// The library type `Hall` leads to the place, and the fill opens the library type `Porch` of another module with a
		/// `Sendable` builder. `Porch` leads to the next `Hall` through types that mostly make nothing, once itself and once through a
		/// `Sendable` builder. No level that the `House` around them is handed leads to that round, so it makes one: a shop’s product
		/// that opens the profile whose posts show products.
		case levelMadeByRoot

		static let drawnInTurn = [Family.frameOfLibrary, .twoWaysBehindGate, .placeInTwoFunctions]
	}

	/// Which types of the loop make a lamp for certain.
	enum Makers: CaseIterable, Equatable {
		case hall
		case study
		case hallAndStudy
		case annex
		case hallAndAnnex
		/// Each way from the `Hall` to the place leads past a maker.
		case everyWay
	}

	/// How a type holds another.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		/// What opens a property of this form.
		var opening: String {
			switch self {
			case .value: ""
			case .instantiator, .sendableInstantiator: ".instantiate()"
			}
		}
	}

	/// What a type holds.
	enum Member: Equatable {
		case lamp
		case receivedLamp(isOnlyIfAvailable: Bool)
		/// The place of a library type, and the type that fills it.
		case place(label: String, fulfilling: String, filler: String, form: Form)
		case type(label: String, name: String, form: Form)
	}

	/// A type of the graph, its name without the seed’s prefix.
	struct DrawnType: Equatable {
		let name: String
		var filling: String?
		var isLibraryType = false
		var isRoot = false
		/// In the order in which the type declares them.
		var members = [Member]()
	}

	/// A module of the graph, with the protocols that it declares.
	struct DrawnModule: Equatable {
		let name: String
		var protocols = [String]()
		/// Whether it knows no module but the first, as a feature’s that another module joins with the others.
		var knowsOnlyFirst = false
		let types: [DrawnType]
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let family: Family?
		let makers: Makers
		let doorForm: Form
		let handleRequiresLamp: Bool
		/// The forms of the fill’s ways back into the loop.
		let formsOfWaysBack: [Form]
		let modules: [DrawnModule]
		/// The walks that the probes take from `House`, each the positions among a type’s ways on, taken round again where a type has fewer.
		let walks: [[Int]]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"B\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		if seed < firstSeedOfFamilies {
			drawLoop(seed: seed)
		} else {
			switch family(ofSeed: seed) {
			case .frameOfLibrary: drawFrameOfLibrary(seed: seed)
			case .twoWaysBehindGate: drawTwoWaysBehindGate(seed: seed)
			case .placeInTwoFunctions: drawPlaceInTwoFunctions(seed: seed)
			case .lampOfCaller: drawLampOfCaller(seed: seed)
			case .levelMadeByRoot: drawLevelMadeByRoot(seed: seed)
			}
		}
	}

	/// The family of a seed from `firstSeedOfFamilies` on.
	private static func family(ofSeed seed: UInt64) -> Family {
		if seed < firstSeedOfLampOfCaller {
			Family.drawnInTurn[Int((seed - firstSeedOfFamilies) % UInt64(Family.drawnInTurn.count))]
		} else if seed < firstSeedOfLevelMadeByRoot {
			.lampOfCaller
		} else {
			.levelMadeByRoot
		}
	}

	private static func drawLoop(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let makers = random.element(of: [Makers.hall, .hall, .hall] + Makers.allCases)
		let handleRequiresLamp = random.percentChance(55)
		let doorForm = random.element(of: [Form.value, .value, .instantiator, .instantiator, .sendableInstantiator])

		func held(_ name: String, through forms: [Form] = Form.allCases, label: String? = nil) -> Member {
			.type(label: label ?? name.lowercased(), name: name, form: random.element(of: forms))
		}
		func perhaps(_ member: Member, percent: Int) -> [Member] {
			random.percentChance(percent) ? [member] : []
		}
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}

		let (hallMakes, studyMakes, annexMakes) = switch makers {
		case .hall: (true, false, false)
		case .study: (false, true, false)
		case .hallAndStudy: (true, true, false)
		case .annex: (false, false, true)
		case .hallAndAnnex: (true, false, true)
		case .everyWay: (false, true, false)
		}
		let hasStudy = studyMakes || random.percentChance(25)
		let hasAnnex = annexMakes || random.percentChance(20)
		let hallHoldsNook = makers != .everyWay && (!hasStudy || random.percentChance(75))
		let hall = type("Hall", isLibraryType: true, (hallHoldsNook ? [held("Nook")] : [])
			+ (hallMakes ? [.lamp] : perhaps(.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp), percent: 10))
			+ (hasStudy ? [held("Study")] : [])
			+ (hasAnnex ? [held("Annex", through: [.value, .instantiator])] : []))
		let study = type("Study", [held("Nook")] + (studyMakes ? [.lamp] : perhaps(.lamp, percent: 50)))
		let annex = type("Annex", isLibraryType: true, [held("Nook")] + (annexMakes ? [.lamp] : perhaps(.lamp, percent: 40)))

		let hasFrame = random.percentChance(20)
		let handle = Member.place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: .value)
		let typeOpenedAgain = random.element(of: ["Hall", "Hall", "Hall", "Hall", "Passage", hasAnnex ? "Annex" : "Hall"])
		let firstWayBack = random.element(of: [Form.sendableInstantiator, .sendableInstantiator, .sendableInstantiator, .instantiator])
		let secondWayBack: [Form] = random.percentChance(15) ? [firstWayBack == .instantiator ? .sendableInstantiator : .instantiator] : []
		let formsOfWaysBack = [firstWayBack] + secondWayBack
		let passage = type("Passage", isLibraryType: random.percentChance(50), [held("Hall")] + perhaps(.lamp, percent: 40))
		let oakDoor = type("OakDoor", filling: "Door", [hasFrame ? held("Frame", through: [.value]) : handle]
			+ perhaps(.lamp, percent: 12)
			+ formsOfWaysBack.enumerated().map { index, form in held(typeOpenedAgain, through: [form], label: "back\(index)") })

		let hasRooms = random.percentChance(75)
		let hasPorch = hasRooms && random.percentChance(80)
		let porch = type("Porch", isLibraryType: true, [held("Nook")])
		let wing = type("Wing", isLibraryType: true, [held("Hall")] + perhaps(held("Nook"), percent: 60) + perhaps(.lamp, percent: 20))
		let house = type("House", isLibraryType: random.percentChance(80), (hasRooms ? [held("Wing")] + (hasPorch ? [held("Porch")] : []) : [held("Hall")] + perhaps(held("Nook"), percent: 60)) + perhaps(.lamp, percent: 15))
		let root = type("Root", isRoot: true, [held("House", through: [.value]), .lamp])

		let nook = type("Nook", [.place(label: "door", fulfilling: "Door", filler: "OakDoor", form: doorForm)])
		let base = [DrawnType(name: "Lamp"), nook]
		let halls = (hasStudy ? [study] : []) + [hall]
		return Draw(
			seed: seed,
			family: nil,
			makers: makers,
			doorForm: doorForm,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: formsOfWaysBack,
			modules: (hasAnnex ? [DrawnModule(name: "Bases", protocols: ["Door"], types: base + [annex]), DrawnModule(name: "Halls", types: halls)] : [DrawnModule(name: "Halls", protocols: ["Door"], types: base + halls)]) + [
				DrawnModule(name: "Doors", protocols: ["Handle"], types: (hasFrame ? [type("Frame", [handle])] : []) + (typeOpenedAgain == "Passage" ? [passage] : []) + [oakDoor]),
			] + (hasRooms ? [DrawnModule(name: "Rooms", types: (hasPorch ? [porch] : []) + [wing])] : []) + [
				DrawnModule(name: "Houses", types: [house]),
				DrawnModule(name: "App", types: [type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]), root]),
			],
			walks: walks(random: &random),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func drawFrameOfLibrary(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let handleRequiresLamp = random.percentChance(15)
		let handleForm = random.element(of: [Form.instantiator, .sendableInstantiator, .sendableInstantiator])
		let formOfWayBack = random.element(of: [Form.instantiator, .instantiator, .sendableInstantiator])
		let hallMakesLamp = random.percentChance(80)
		let hasPorch = random.percentChance(50)
		let first = random.percentChance(40) ? "Hall" : "Room"
		let hasLobby = random.percentChance(75)
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}
		func opening(_ name: String, through form: Form = .instantiator) -> Member {
			.place(label: "\(name.lowercased())Builder", fulfilling: "\(name)Screen", filler: name, form: form)
		}
		let lampFromAbove = Member.receivedLamp(isOnlyIfAvailable: true)
		let modules = [
			DrawnModule(name: "Bases", protocols: ["Door", "Handle", "HallScreen", "RoomScreen"] + (hasPorch ? ["PorchScreen"] : []), types: [DrawnType(name: "Lamp")] + (hasLobby ? [type("Lobby", isLibraryType: true, [opening(first)])] : [])),
		] + (hasPorch ? [DrawnModule(name: "Porches", knowsOnlyFirst: true, types: [type("Porch", filling: "PorchScreen", isLibraryType: true, [opening("Room", through: formOfWayBack)])])] : []) + [
			DrawnModule(name: "Halls", knowsOnlyFirst: true, types: [
				type("Hall", filling: "HallScreen", isLibraryType: true, [hasPorch ? opening("Porch") : opening("Room", through: formOfWayBack), hallMakesLamp ? .lamp : lampFromAbove]),
			]),
			DrawnModule(name: "Rooms", knowsOnlyFirst: true, types: [
				type("Room", filling: "RoomScreen", isLibraryType: true, [opening("Hall"), .place(label: "door", fulfilling: "Door", filler: "OakDoor", form: .value)] + (random.percentChance(70) ? [lampFromAbove] : [])),
			]),
			DrawnModule(name: "Frames", knowsOnlyFirst: true, types: [
				type("Frame", isLibraryType: true, [.place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: handleForm)] + (random.percentChance(20) ? [lampFromAbove] : [])),
			]),
			DrawnModule(name: "Houses", types: [
				type("OakDoor", filling: "Door", [.type(label: "frame", name: "Frame", form: .value)]),
				type("House", isLibraryType: true, [hasLobby ? .type(label: "lobby", name: "Lobby", form: .value) : opening(first)]),
			]),
			DrawnModule(name: "App", types: [
				type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]),
				type("Root", isRoot: true, [.type(label: "house", name: "House", form: .value)] + (random.percentChance(40) ? [.lamp] : [])),
			]),
		]
		return Draw(
			seed: seed,
			family: .frameOfLibrary,
			makers: .hall,
			doorForm: .value,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: [formOfWayBack],
			modules: modules,
			walks: walks(random: &random),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func drawTwoWaysBehindGate(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let handleRequiresLamp = random.percentChance(50)
		let gateForm = random.element(of: [Form.instantiator, .sendableInstantiator, .sendableInstantiator])
		let boothMakesLamp = random.percentChance(25)
		let studyMakesLamp = random.percentChance(80)
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}
		func held(_ name: String) -> Member {
			.type(label: name.lowercased(), name: name, form: random.element(of: [.value, .value, .instantiator]))
		}
		let modules = [
			DrawnModule(name: "Halls", protocols: ["Handle", "Gate"], types: [
				DrawnType(name: "Lamp"),
				type("Nook", [.place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: .value)]),
				type("Booth", [held("Nook")] + (boothMakesLamp ? [.lamp] : [])),
				type("Study", [held("Nook")] + (studyMakesLamp ? [.lamp] : [])),
				type("Annex", isLibraryType: true, [held(random.percentChance(50) || boothMakesLamp ? "Booth" : "Nook"), held("Study")]),
				type("Hall", isLibraryType: true, [.place(label: "gate", fulfilling: "Gate", filler: "OakGate", form: gateForm)] + (random.percentChance(85) ? [.lamp] : [])),
			]),
			DrawnModule(name: "App", types: [
				type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]),
				type("OakGate", filling: "Gate", [held("Annex")]),
				type("House", [held("Hall")]),
				type("Root", isRoot: true, [.type(label: "house", name: "House", form: .value), .lamp]),
			]),
		]
		return Draw(
			seed: seed,
			family: .twoWaysBehindGate,
			makers: boothMakesLamp && studyMakesLamp ? .everyWay : .hallAndStudy,
			doorForm: gateForm,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: [],
			modules: modules,
			walks: walks(random: &random),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func drawPlaceInTwoFunctions(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let handleRequiresLamp = random.percentChance(70)
		let doorFormOfHall = random.element(of: [Form.sendableInstantiator, .sendableInstantiator, .instantiator])
		let doorFormOfStudy = random.element(of: [Form.instantiator, .instantiator, .sendableInstantiator])
		let formOfWayBack = random.element(of: Form.allCases)
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}
		func door(_ form: Form) -> Member {
			.place(label: "door", fulfilling: "Door", filler: "OakDoor", form: form)
		}
		let hall = type("Hall", isLibraryType: true, [door(doorFormOfHall), .type(label: "study", name: "Study", form: random.element(of: [.value, .value, .instantiator]))] + (random.percentChance(20) ? [.lamp] : []))
		let modules = [
			DrawnModule(name: "Halls", protocols: ["Door"], types: [
				DrawnType(name: "Lamp"),
				type("Study", isLibraryType: random.percentChance(80), [door(doorFormOfStudy), .lamp]),
				hall,
			]),
			DrawnModule(name: "Doors", protocols: ["Handle"], types: [
				type("OakDoor", filling: "Door", [
					.type(label: "back0", name: random.percentChance(75) ? "Study" : "Hall", form: formOfWayBack),
					.place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: random.element(of: [.value, .instantiator, .instantiator])),
				]),
				type("House", isLibraryType: random.percentChance(80), [.type(label: "hall", name: "Hall", form: .value)]),
			]),
			DrawnModule(name: "App", types: [
				type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]),
				type("Root", isRoot: true, [.type(label: "house", name: "House", form: .value), .lamp]),
			]),
		]
		return Draw(
			seed: seed,
			family: .placeInTwoFunctions,
			makers: hall.members.contains(.lamp) ? .hallAndStudy : .study,
			doorForm: doorFormOfHall,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: [formOfWayBack],
			modules: modules,
			walks: walks(random: &random),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func drawLampOfCaller(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let handleRequiresLamp = random.percentChance(10)
		let studyMakesLamp = random.percentChance(90)
		let nookReadsLamp = random.percentChance(85)
		let doorForm = random.element(of: [Form.value, .value, .value, .value, .instantiator, .sendableInstantiator])
		let formOfWayBack = random.element(of: [Form.sendableInstantiator, .sendableInstantiator, .sendableInstantiator, .instantiator])
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}
		func held(_ name: String, through forms: [Form] = [.instantiator, .instantiator, .instantiator, .value]) -> Member {
			.type(label: name.lowercased(), name: name, form: random.element(of: forms))
		}
		let modules = [
			DrawnModule(name: "Halls", protocols: ["Door", "Handle"], types: [
				DrawnType(name: "Lamp"),
				type("Nook", [.place(label: "door", fulfilling: "Door", filler: "OakDoor", form: doorForm)] + (nookReadsLamp ? [.receivedLamp(isOnlyIfAvailable: true)] : [])),
				type("Study", [held("Nook")] + (studyMakesLamp ? [.lamp] : [])),
				type("Hall", isLibraryType: true, [held("Nook"), held("Study")]),
			]),
			DrawnModule(name: "Houses", types: [
				type("Loft", [.place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: .value), held("Hall", through: [formOfWayBack])]),
				type("OakDoor", filling: "Door", [held("Loft")]),
				type("House", isLibraryType: true, [held("Hall")]),
			]),
			DrawnModule(name: "App", types: [
				type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]),
				type("Root", isRoot: true, [.type(label: "house", name: "House", form: .value), .lamp]),
			]),
		]
		return Draw(
			seed: seed,
			family: .lampOfCaller,
			makers: .study,
			doorForm: doorForm,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: [formOfWayBack],
			modules: modules,
			walks: walks(random: &random),
			integration: random.percentChance(75) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func drawLevelMadeByRoot(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let handleRequiresLamp = random.percentChance(50)
		let hasStudy = random.percentChance(75)
		let studyMakesLamp = random.percentChance(20)
		let doorForm = random.element(of: [Form.value, .value, .value, .instantiator, .sendableInstantiator])
		let formOfWayBack = random.element(of: [Form.sendableInstantiator, .sendableInstantiator, .sendableInstantiator, .instantiator])
		func type(_ name: String, filling: String? = nil, isLibraryType: Bool = false, isRoot: Bool = false, _ members: [Member]) -> DrawnType {
			DrawnType(name: name, filling: filling, isLibraryType: isLibraryType, isRoot: isRoot, members: random.percentChance(50) ? members.reversed() : members)
		}
		func held(_ name: String, label: String? = nil, through forms: [Form]) -> Member {
			.type(label: label ?? name.lowercased(), name: name, form: random.element(of: forms))
		}
		let modules = [
			DrawnModule(name: "Halls", protocols: ["Door", "Handle"], types: [
				DrawnType(name: "Lamp"),
				type("Nook", [.place(label: "door", fulfilling: "Door", filler: "OakDoor", form: doorForm)]),
				type("Hall", isLibraryType: true, [held("Nook", through: [.instantiator, .instantiator, .value]), .receivedLamp(isOnlyIfAvailable: false)]),
			]),
			DrawnModule(name: "Houses", types: (hasStudy ? [type("Study", [held("Hall", through: [.value, .value, .instantiator])] + (studyMakesLamp ? [.lamp] : []))] : []) + [
				type("Loft", [held(hasStudy ? "Study" : "Hall", through: [.instantiator, .instantiator, .value])]),
				type("Porch", isLibraryType: true, [held("Loft", through: [.value, .value, .instantiator]), held("Loft", label: "furtherLoft", through: [.sendableInstantiator])]),
			]),
			DrawnModule(name: "Doors", types: [
				type("OakDoor", filling: "Door", [.type(label: "porch", name: "Porch", form: formOfWayBack), .place(label: "handle", fulfilling: "Handle", filler: "BrassHandle", form: .value), .receivedLamp(isOnlyIfAvailable: false)]),
				type("House", isLibraryType: true, [held("Hall", through: [.instantiator, .instantiator, .value])]),
			]),
			DrawnModule(name: "App", types: [
				type("BrassHandle", filling: "Handle", [.receivedLamp(isOnlyIfAvailable: !handleRequiresLamp)]),
				type("Root", isRoot: true, [.type(label: "house", name: "House", form: .value), .lamp]),
			]),
		]
		return Draw(
			seed: seed,
			family: .levelMadeByRoot,
			makers: .hall,
			doorForm: doorForm,
			handleRequiresLamp: handleRequiresLamp,
			formsOfWaysBack: [formOfWayBack],
			modules: modules,
			walks: walks(random: &random),
			integration: random.percentChance(75) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static func walks(random: inout GraphFuzzerRandomNumberGenerator) -> [[Int]] {
		(0..<walkCount).map { _ in (0..<stepsOfWalk).map { _ in random.integer(in: 0...5) } }
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lamp beside place reached twice seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it, all in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		return draw.modules.enumerated().map { index, module in
			// `Doors` and `Rooms` know nothing of each other.
			let dependencies = draw.modules.prefix(module.knowsOnlyFirst ? min(index, 1) : index).map(\.name).filter { !(module.name == "Rooms" && $0 == "Doors") }
			let content = module.protocols.map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + module.types.map { declaration(of: $0, in: draw) }
			return ModuleFixture(
				name: module.name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(module.name).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" } + [""] + content).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: a walk each, whose every handle is read.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let membersByType = Dictionary(uniqueKeysWithValues: draw.modules.flatMap(\.types).map { ($0.name, $0.members) })
		return draw.walks.enumerated().map { number, walk in
			var statements = ["var reads = [String]()", "let node0 = root.house"]
			var expected = [String]()
			var nearestLamp = membersByType["Root"]?.contains(.lamp) == true ? "root.lamp" : "nil"
			var type = "House"
			var isAtEnd = false
			for (index, way) in walk.enumerated() where !isAtEnd {
				let members = membersByType[type] ?? []
				if members.contains(.lamp) {
					nearestLamp = "node\(index).lamp"
				}
				var ways = [(type: String, expression: String)]()
				for member in members {
					switch member {
					case let .type(label, name, form):
						if name == "Frame" {
							// The frame leads nowhere but to the handle.
							let formOfHandle = membersByType[name]?.compactMap { member -> Form? in
								switch member {
								case let .place(_, _, _, form): form
								case .lamp, .receivedLamp, .type: nil
								}
							}.first ?? .value
							statements.append(reading("node\(index).\(label).handle\(formOfHandle.opening)", expecting: nearestLamp, in: draw))
							expected.append("its lamp")
						} else {
							ways.append((name, "node\(index).\(label)\(form.opening)"))
						}
					case let .place(label, _, filler, form):
						if filler == "BrassHandle" {
							statements.append(reading("node\(index).\(label)\(form.opening)", expecting: nearestLamp, in: draw))
							expected.append("its lamp")
						} else {
							ways.append((filler, "node\(index).\(label)\(form.opening) as! \(prefix)\(filler)"))
						}
					case .lamp, .receivedLamp:
						break
					}
				}
				if ways.isEmpty {
					isAtEnd = true
				} else {
					let next = ways[way % ways.count]
					statements += ["let node\(index + 1) = \(next.expression)", "_ = node\(index + 1)"]
					type = next.type
				}
			}
			statements += ["return reads.joined(separator: \", \")"]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "handles of walk \(number)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: expected.joined(separator: ", "),
			)
		}
	}

	// MARK: Private

	private static let walkCount = 6
	private static let stepsOfWalk = 24

	private static func reading(_ handle: String, expecting lamp: String, in draw: Draw) -> String {
		"reads.append((\(handle) as! \(draw.typePrefix)BrassHandle).lamp === \(lamp) ? \"its lamp\" : \"another lamp\")"
	}

	private static func declaration(of type: DrawnType, in draw: Draw) -> String {
		let prefix = draw.typePrefix
		let properties = type.members.map { member -> (attribute: String, label: String, type: String) in
			switch member {
			case .lamp:
				("@Instantiated", "lamp", "\(prefix)Lamp")
			case let .receivedLamp(isOnlyIfAvailable):
				isOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?") : ("@Received", "lamp", "\(prefix)Lamp")
			case let .place(label, fulfilling, filler, form):
				switch form {
				case .value: ("@Instantiated", label, "any \(prefix)\(fulfilling)")
				case .instantiator: ("@Instantiated(fulfilledByType: \"\(prefix)\(filler)\")", label, "ErasedInstantiator<(), any \(prefix)\(fulfilling)>")
				case .sendableInstantiator: ("@Instantiated(fulfilledByType: \"\(prefix)\(filler)\")", label, "SendableErasedInstantiator<(), any \(prefix)\(fulfilling)>")
				}
			case let .type(label, name, form):
				switch form {
				case .value: ("@Instantiated", label, prefix + name)
				case .instantiator: ("@Instantiated", label, "Instantiator<\(prefix)\(name)>")
				case .sendableInstantiator: ("@Instantiated", label, "SendableInstantiator<\(prefix)\(name)>")
				}
			}
		}
		let arguments = (type.isRoot ? ["isRoot: true"] : [])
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
