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

/// The draw of a library type that leads to one open place on several ways, where a way holds one or two `lamp`s. The app’s
/// type in that place reads `lamp`, and gets the nearest above it or an error, never one further out: a library tells an app of
/// one declaration for each value, and keeps the nearest maker of each way (`CallPassingUpPlaces.nearestPathDeclarations`).
///
/// `Core` declares the library types `House` and `Hall`, whose places `wallBuilder` and, in half of the graphs, `doorBuilder` the
/// app fills. `Rooms` declares `Room`, whose place `view` it fills too. `Towns` declares `Town`, which opens a `House` and `Hall`,
/// and `Ward`. `Regions` declares `Region`, which opens each way (`Way`), and what stands on it. `App`’s `View` fills `view`
/// and opens `Hall`, so `Picture`, which reads `lamp`, is a fill inside a fill. Every type’s name starts with `W<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Picture` at the end of a way holds the `lamp` nearest above it.
///
/// The axes of the shape matrix the draw draws:
/// - The ways: drawn, one to three of the six kinds, in any order of `Region`’s properties.
/// - Who hands the nearer value: drawn, the type itself builds it, is forwarded it, or has none (`Way.nearer`).
/// - A second value further out on the same way: drawn, built or forwarded by a `Loft` that opens the way (`Way.outer`).
/// - A `lamp` that `View` forwards to the `Hall` it opens: drawn (`hallIsForwardedLamp`), so the fill’s call takes the label as an
///   argument while a type above the fill holds one of its own.
/// - Mocks: drawn (`readsMock`), every library type then has a public mock, and `Root.mock()` is read beside `Root()`.
/// - How many places the readers fill: drawn, one or two (`hasSecondPlace`).
/// - How the value is read: drawn, required or only if available, with a `lamp` of `Root`’s or without.
/// - Declaration order: drawn, for all types at once, beside the order of the ways.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A value of another type under the label: `SafeDIToolLibraryPlaceReadsLabelOfTwoTypesTests` holds them.
/// - Two modules’ types of one name: `GraphFuzzerTypeNameOfTwoModulesDraw` draws them.
/// - A library type’s own `mock()`: it takes the places as its parameters, so no generated code picks the value.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerTwoValuesOnOneWayDraw {
	/// "TwoLamps" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F4C616D7073

	/// Where a `lamp` of a way comes from.
	enum Source: CaseIterable, Equatable {
		case forwarded
		case built
		case none
	}

	/// What `Region` opens, and what stands between it and `Room`.
	enum WayKind: String, CaseIterable, Equatable {
		/// A plain type that holds `Room` lazily.
		case yard = "Yard"
		/// A plain type that opens `Room` through a builder.
		case lane = "Lane"
		/// A library type of another module that builds `Room` at once.
		case house = "House"
		/// A library type that builds such a type and opens `Hall` itself.
		case town = "Town"
		/// A library type that opens a plain type of its module, which holds `Room` lazily.
		case ward = "Ward"

		/// Whether the type that holds the nearer `lamp` can be forwarded it: `Region` or the `Loft` opens it.
		var opensHolderOfNearerLamp: Bool {
			switch self {
			case .yard, .lane:
				true
			case .house, .town, .ward:
				false
			}
		}
	}

	/// One way from `Region` to the place.
	struct Way: Equatable {
		let kind: WayKind
		/// The `lamp` of the type next to `Room`.
		let nearer: Source
		/// The `lamp` of a `Loft` that `Region` opens and that opens the way, or `none` where `Region` opens the way itself.
		let outer: Source
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let ways: [Way]
		let hallIsForwardedLamp: Bool
		let readsMock: Bool
		let hasSecondPlace: Bool
		let rootHasLamp: Bool
		let readIsOnlyIfAvailable: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The same app whose `Region` declares its ways in the reverse order.
		var withWaysReversed: Draw {
			Draw(seed: seed, ways: ways.reversed(), hallIsForwardedLamp: hallIsForwardedLamp, readsMock: readsMock, hasSecondPlace: hasSecondPlace, rootHasLamp: rootHasLamp, readIsOnlyIfAvailable: readIsOnlyIfAvailable, isReversed: isReversed, integration: integration)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var kinds = WayKind.allCases
		let ways = (0..<random.element(of: [1, 2, 2, 3])).map { _ in
			let kind = random.element(of: kinds)
			kinds.removeAll { $0 == kind }
			return Way(
				kind: kind,
				nearer: random.element(of: kind.opensHolderOfNearerLamp ? [.built, .built, .forwarded, .none] : [.built, .built, .none]),
				outer: random.element(of: [.built, .built, .forwarded, .none, .none]),
			)
		}
		let readIsOnlyIfAvailable = random.percentChance(60)
		return Draw(
			seed: seed,
			ways: ways,
			hallIsForwardedLamp: random.percentChance(25),
			readsMock: random.percentChance(40),
			hasSecondPlace: random.percentChance(50),
			rootHasLamp: random.percentChance(readIsOnlyIfAvailable ? 70 : 100),
			readIsOnlyIfAvailable: readIsOnlyIfAvailable,
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "two values on one way seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "W\(draw.seed)_"
		let mock = draw.readsMock ? ", generateMock: .public" : ""
		let library = "@Instantiable(generateDependencyTree: true\(mock))"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func lamp(from source: Source) -> [Member] {
			switch source {
			case .forwarded: [Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")]
			case .built: [instantiated("lamp", "\(prefix)Lamp")]
			case .none: []
			}
		}
		func fulfilling(_ type: String, isLibrary: Bool = false) -> String {
			"@Instantiable(\(isLibrary ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(type)).self]\(isLibrary ? mock : ""))"
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func way(_ kind: WayKind) -> Way? {
			draw.ways.first { $0.kind == kind }
		}
		let hallBuilder = instantiated("hallBuilder", "SendableInstantiator<\(prefix)Hall>")
		let lazyRoom = instantiated("room", "LazilyInstantiated<\(prefix)Room>")
		let core = [
			["Resting", "Viewing", "Hanging", "Standing"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }.joined(),
			declaration(of: "Lamp"),
		] + [(WayKind.house, "House"), (.town, "Manor")].compactMap { kind, name in
			way(kind).map { declaration(of: name, macro: library, [instantiated("den", "any \(prefix)Resting")] + lamp(from: $0.nearer)) }
		} + [
			declaration(of: "Hall", macro: library, (draw.hallIsForwardedLamp ? lamp(from: .forwarded) : []) + [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Picture\")", label: "wallBuilder", type: "ErasedInstantiator<(), any \(prefix)Hanging>"),
			] + (draw.hasSecondPlace ? [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Statue\")", label: "doorBuilder", type: "ErasedInstantiator<(), any \(prefix)Standing>"),
			] : [])),
		]
		let rooms = [
			declaration(of: "Room", macro: fulfilling("Resting", isLibrary: true), conformance: "Resting", [instantiated("view", "any \(prefix)Viewing")]),
		]
		let towns = [
			way(.town).map { _ in declaration(of: "Town", macro: library, [instantiated("manor", "\(prefix)Manor"), hallBuilder]) },
			way(.ward).map { declaration(of: "Court", [lazyRoom] + lamp(from: $0.nearer)) },
			way(.ward).map { _ in declaration(of: "Ward", macro: library, [instantiated("courtBuilder", "Instantiator<\(prefix)Court>")]) },
		].compactMap(\.self)
		let regions = [
			way(.yard).map { declaration(of: "Yard", [lazyRoom] + lamp(from: $0.nearer)) },
			way(.lane).map { declaration(of: "Lane", lamp(from: $0.nearer) + [instantiated("roomBuilder", "Instantiator<\(prefix)Room>")]) },
		].compactMap(\.self) + draw.ways.filter { $0.outer != .none }.map { way in
			declaration(of: "Loft\(way.kind.rawValue)", lamp(from: way.outer) + [instantiated("wayBuilder", "\(way.kind == .town ? "Sendable" : "")Instantiator<\(prefix)\(way.kind.rawValue)>")])
		} + [
			declaration(of: "Region", macro: library, draw.ways.map { way in
				let opened = "\(way.outer == .none ? "" : "Loft")\(way.kind.rawValue)"
				return instantiated("\(way.kind)Builder", "\(way.kind == .town ? "Sendable" : "")Instantiator<\(prefix)\(opened)>")
			}),
		]
		let readLamp = draw.readIsOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
			: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let app = [
			declaration(of: "Picture", macro: fulfilling("Hanging"), conformance: "Hanging", [readLamp]),
		] + (draw.hasSecondPlace ? [declaration(of: "Statue", macro: fulfilling("Standing"), conformance: "Standing", [readLamp])] : []) + [
			declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", [hallBuilder]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true\(draw.readsMock ? ", generateMock: true" : ""))", (draw.rootHasLamp ? lamp(from: .built) : []) + [instantiated("region", "\(prefix)Region")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Core", core, dependencies: []),
			module("Rooms", rooms, dependencies: ["Core"]),
			module("Towns", towns, dependencies: ["Core", "Rooms"]),
			module("Regions", regions, dependencies: ["Core", "Rooms", "Towns"]),
			module("App", app, dependencies: ["Core", "Regions", "Rooms", "Towns"]),
		]
	}

	/// The probes of `draw`’s graph: one for each reader at the end of each way, and one for each that `Town`’s own `hallBuilder`
	/// opens.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "W\(draw.seed)_"
		let handedToHall = draw.hallIsForwardedLamp ? "lampOfHall" : ""
		let readers = [("wallBuilder", "Picture")] + (draw.hasSecondPlace ? [("doorBuilder", "Statue")] : [])
		return (draw.readsMock ? ["Root()", "Root.mock()"] : ["Root()"]).flatMap { root in draw.ways.map { (root, $0) } }.flatMap { root, way -> [GraphFuzzerTemplateDraw.ProbePath] in
			var statements = ["let root = \(prefix)\(root)"] + (draw.hallIsForwardedLamp ? ["let lampOfHall = \(prefix)Lamp()"] : [])
			var nearest = draw.rootHasLamp ? "root.lamp" : "(nil as \(prefix)Lamp?)"
			var opened = "root.region.\(way.kind)Builder"
			/// Opens `opened` as `name`, whose `lamp` comes from `source`.
			func open(as name: String, lampFrom source: Source) {
				switch source {
				case .forwarded:
					statements += ["let lampOf\(name) = \(prefix)Lamp()", "let \(name) = \(opened).instantiate(lampOf\(name))"]
					nearest = "lampOf\(name)"
				case .built:
					statements.append("let \(name) = \(opened).instantiate()")
					nearest = "\(name).lamp"
				case .none:
					statements.append("let \(name) = \(opened).instantiate()")
				}
			}
			if way.outer != .none {
				open(as: "loft", lampFrom: way.outer)
				opened = "loft.wayBuilder"
			}
			let nearestAboveWay = nearest
			let room: String
			switch way.kind {
			case .yard:
				open(as: "yard", lampFrom: way.nearer)
				room = "yard.room.instance"
			case .lane:
				open(as: "lane", lampFrom: way.nearer)
				room = "lane.roomBuilder.instantiate()"
			case .house:
				open(as: "house", lampFrom: way.nearer)
				room = "(house.den as! \(prefix)Room)"
			case .town:
				open(as: "town", lampFrom: .none)
				nearest = way.nearer == .none ? nearest : "town.manor.lamp"
				room = "(town.manor.den as! \(prefix)Room)"
			case .ward:
				open(as: "ward", lampFrom: .none)
				opened = "ward.courtBuilder"
				open(as: "court", lampFrom: way.nearer)
				room = "court.room.instance"
			}
			func probes(_ name: String, hall: String, nearest: String) -> [GraphFuzzerTemplateDraw.ProbePath] {
				let nearest = draw.hallIsForwardedLamp ? handedToHall : nearest
				return readers.map { place, reader in
					.init(
						name: "\(name)’s \(reader) in \(root)",
						expression: "{ () -> String in \(statements.joined(separator: "; ")); return (\(hall).\(place).instantiate() as! \(prefix)\(reader)).lamp === \(nearest) ? \"the nearest lamp\" : \"another lamp\" }()",
						expected: "the nearest lamp",
					)
				}
			}
			let ofWay = probes("the \(way.kind)", hall: "(\(room).view as! \(prefix)View).hallBuilder.instantiate(\(handedToHall))", nearest: nearest)
			return way.kind == .town ? ofWay + probes("the town’s own hall", hall: "town.hallBuilder.instantiate(\(handedToHall))", nearest: nearestAboveWay) : ofWay
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
