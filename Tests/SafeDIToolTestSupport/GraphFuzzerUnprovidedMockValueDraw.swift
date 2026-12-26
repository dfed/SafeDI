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
import Testing

/// The draw of a value that nothing builds, which a mock takes in one form or two. `App`'s `Room` instantiates `outside:
/// Outside`, and `Outside`, a class of `Kit`, isn't `@Instantiable`, so every mock that builds `Room` takes the value. `Hall`,
/// which has a public mock in half the graphs and an internal one in the rest, builds `Room` by value, in a builder or
/// lazily, and may hold a value under the same label: received, or instantiated like `Room`'s. In half the graphs `Hall`
/// also builds `Guest`, which is forwarded its own `outside` and builds a `Room` of its own. `Annex`, mocked too, builds `Room` in a form of its own, so
/// one mock of the module may take the value plainly and the other as a `@Sendable` autoclosure. `Desk` receives `outside`
/// from the type that builds it.
///
/// `Loft`, a third mocked type, builds `Attic`, which instantiates `outside: Outside?` only if available, so it holds `nil`
/// in an app as in a mock, and builds `Note`, which requires that optional. In half the graphs `Loft` receives an `outside`
/// of its own, which `Attic`'s `nil` hides from `Note`. A look-up that passes `Attic`'s declaration by hands `Note` the value
/// of `Loft`, or refuses the mock where a `@Sendable` function builds `Attic` and nothing above holds a value.
///
/// `Lobby`, a fourth mocked type, instantiates `outside: Outside` and is built again by its `Gate`. `Closet`, which `Lobby` or
/// `Gate` builds, instantiates `outside: Outside?` only if available. The value `mock()` takes reaches `Lobby` in every round. A
/// mock that counts it as a value nothing provides hands the next round `nil`, which doesn't compile.
///
/// The probe hands each parameter and each forwarded property an `Outside` with a name of its own and reads the names back:
/// `Room` and its `Desk` hold the value the mock took for `Room`, `Hall` and its `Desk` the one the mock took for `Hall`, and
/// `Guest` and its `Desk` the forwarded one. SafeDI 2.4.6 gives the same names.
///
/// Every type's name starts with `V<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation. The form a
///   mock takes the value in follows from the builders it stands beneath, whatever their order.
/// - `outside` received optional or only if available where no type above declares it: such a receive may be `nil`, so it is
///   an override and not a parameter of `mock()`. `SafeDIToolMockUnprovidedValueTests` holds those shapes.
/// - Two parents of which one provides the label: `Guest` is forwarded its own `outside`, and `Room` instantiates one
///   beside it, which is that cell.
/// - A loop of a public mock: `SafeDIToolPublicMockReleasedValueTests` and `SafeDIToolPublicMockPassedBuilderReleasedValueTests` hold
///   them.
/// - What `Closet` holds: 2.4.6 hands it an override in some rounds alone, which
///   `SafeDIToolMockLoopUnprovidedReleasedValueTests` holds.
/// - The integrations apart: `Kit` is a module without a dependency tree and holds only the value, so both integrations
///   write `App` alike.
enum GraphFuzzerUnprovidedMockValueDraw {
	/// "Unprovid" in ASCII.
	static let randomSeedMask: UInt64 = 0x556E70726F766964

	/// How a type builds another.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property's label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	/// What `Hall` declares under the label `outside`.
	enum HallDeclaration: String, CaseIterable, Equatable {
		case nothing
		case received
		case instantiated
	}

	/// The third mock's types: `Loft`, `Attic` and `Note`.
	struct Attic: Equatable {
		/// "UnprovAt" in ASCII, a stream of its own, so that the rest of a seed's graph is drawn as without these types.
		static let randomSeedMask: UInt64 = 0x556E70726F764174

		/// How `Loft` builds `Attic`.
		let edge: Edge
		/// How `Attic` builds `Note`.
		let noteEdge: Edge
		/// Whether `Loft` receives an `outside` of its own.
		let loftReceivesValue: Bool
	}

	/// The fourth mock's types: `Lobby`, `Gate` and `Closet`.
	struct Lobby: Equatable {
		/// "UnprovLo" in ASCII, a stream of its own, so that the rest of a seed's graph is drawn as without these types.
		static let randomSeedMask: UInt64 = 0x556E70726F764C6F

		/// How `Lobby` builds `Gate`.
		let gateEdge: Edge
		/// How `Gate` builds `Lobby` again: in an instantiator, without which SafeDI rejects the loop.
		let lobbyEdge: Edge
		/// Whether `Gate` builds `Closet`, and not `Lobby`.
		let gateHoldsCloset: Bool

		/// Whether a loop is entered plainly and goes on in a `@Sendable` function, so that a plain and a `@Sendable` function
		/// build `Gate`.
		var buildsGateInTwoForms: Bool {
			gateEdge != .sendableInstantiator && lobbyEdge == .sendableInstantiator
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let hallDeclaration: HallDeclaration
		let hallMockIsPublic: Bool
		/// How `Hall` builds `Room`.
		let hallEdge: Edge
		/// How `Annex` builds `Room`.
		let annexEdge: Edge
		/// How `Hall` builds `Guest`, or `nil` where it doesn't.
		let guestEdge: Edge?
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		let attic: Attic
		let lobby: Lobby

		var typePrefix: String {
			"V\(seed)_"
		}

		/// Whether the label stands for another value in or beneath the mocked `Hall` too.
		var labelStandsForAnotherValue: Bool {
			hallDeclaration == .received || guestEdge != nil
		}

		/// Whether a type the mocked `Hall` builds in no `@Sendable` function instantiates `outside`.
		var hallMockTakesPlainBuilder: Bool {
			hallDeclaration == .instantiated || hallEdge != .sendableInstantiator || guestEdge == .instantiator
		}

		/// Whether a type the mocked `Hall` builds in a `@Sendable` function instantiates `outside`.
		var hallMockTakesSendableBuilder: Bool {
			hallEdge == .sendableInstantiator || guestEdge == .sendableInstantiator
		}

		/// Whether one of the two mocks builds `Room` in a `@Sendable` function and the other doesn't.
		var mocksTakeTheValueInTwoForms: Bool {
			(hallEdge == .sendableInstantiator || guestEdge == .sendableInstantiator) != (annexEdge == .sendableInstantiator)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var atticRandom = GraphFuzzerRandomNumberGenerator(seed: seed ^ Attic.randomSeedMask)
		var lobbyRandom = GraphFuzzerRandomNumberGenerator(seed: seed ^ Lobby.randomSeedMask)
		return Draw(
			seed: seed,
			hallDeclaration: random.element(of: HallDeclaration.allCases),
			hallMockIsPublic: random.percentChance(50),
			hallEdge: random.element(of: Edge.allCases),
			annexEdge: random.element(of: Edge.allCases),
			guestEdge: random.percentChance(50) ? random.element(of: [.instantiator, .sendableInstantiator]) : nil,
			isReversed: random.percentChance(50),
			attic: Attic(
				edge: atticRandom.element(of: Edge.allCases),
				noteEdge: atticRandom.element(of: Edge.allCases),
				loftReceivesValue: atticRandom.percentChance(50),
			),
			lobby: Lobby(
				gateEdge: lobbyRandom.element(of: Edge.allCases),
				lobbyEdge: lobbyRandom.element(of: [.instantiator, .sendableInstantiator]),
				gateHoldsCloset: lobbyRandom.percentChance(50),
			),
		)
	}

	/// The modules of `draw`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let kit = """
		public final class \(prefix)Outside: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		"""
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let outside = "\(prefix)Outside"
		let desk = (attribute: "@Instantiated", label: "desk", type: "\(prefix)Desk")
		let hallsOwn: [(attribute: String, label: String, type: String)] = switch draw.hallDeclaration {
		case .nothing:
			[]
		case .received:
			[("@Received", "outside", outside), desk]
		case .instantiated:
			[("@Instantiated", "outside", outside), desk]
		}
		let guest = draw.guestEdge.map { [(attribute: "@Instantiated", label: "guest", type: $0.spelling(of: "\(prefix)Guest"))] } ?? []
		let closet = [(attribute: "@Instantiated", label: "closet", type: "\(prefix)Closet")]
		let declarations = [
			type("Desk", [("@Received", "outside", outside)]),
			type("Room", [("@Instantiated", "outside", outside), desk]),
			type("Hall", attribute: "@Instantiable(generateMock: \(draw.hallMockIsPublic ? ".public" : "true"))", hallsOwn + [("@Instantiated", "room", draw.hallEdge.spelling(of: "\(prefix)Room"))] + guest),
			type("Annex", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "room", draw.annexEdge.spelling(of: "\(prefix)Room"))]),
			type("Note", [("@Received", "outside", "\(outside)?")]),
			type("Attic", [("@Instantiated(onlyIfAvailable: true)", "outside", "\(outside)?"), ("@Instantiated", "note", draw.attic.noteEdge.spelling(of: "\(prefix)Note"))]),
			type("Loft", attribute: "@Instantiable(generateMock: true)", (draw.attic.loftReceivesValue ? [("@Received", "outside", outside)] : []) + [("@Instantiated", "attic", draw.attic.edge.spelling(of: "\(prefix)Attic"))]),
			type("Closet", [("@Instantiated(onlyIfAvailable: true)", "outside", "\(outside)?")]),
			type("Gate", [("@Instantiated", "lobby", draw.lobby.lobbyEdge.spelling(of: "\(prefix)Lobby"))] + (draw.lobby.gateHoldsCloset ? closet : [])),
			type("Lobby", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "outside", outside), ("@Instantiated", "gate", draw.lobby.gateEdge.spelling(of: "\(prefix)Gate"))] + (draw.lobby.gateHoldsCloset ? [] : closet)),
		] + (guest.isEmpty ? [] : [type("Guest", [("@Forwarded", "outside", outside), desk, ("@Instantiated", "room", "\(prefix)Room")])])
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": kit]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + declarations.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probes of `draw`'s graph, each reading the names of the values that the types of one mock hold.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func probe(_ name: String, _ statements: [String], _ reads: [(expression: String, name: String)]) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let read = "return [\(reads.map(\.expression).joined(separator: ", "))].map(\\.name).joined(separator: \" \")"
			return .init(name: name, expression: "{ () -> String in \((statements + [read]).joined(separator: "; ")) }()", expected: reads.map(\.name).joined(separator: " "))
		}
		// `Hall`'s own value and `Room`'s are two parameters only where `Hall` receives its own. A public mock takes a builder
		// of each value a type instantiates, and a `@Sendable` one for the types built inside a `@Sendable` function. Another
		// mock takes the value itself, under its type's name too where the label stands for another value.
		let hallReceives = draw.hallDeclaration == .received
		let builderLabel = "v\(draw.seed)_Outside"
		let roomArguments = if draw.hallMockIsPublic {
			(draw.hallMockTakesPlainBuilder ? ["\(builderLabel)Builder: { roomValue }"] : [])
				+ (draw.hallMockTakesSendableBuilder ? ["\(builderLabel)SendableBuilder: { roomValue }"] : [])
		} else {
			[draw.labelStandsForAnotherValue ? "outside_\(prefix)Outside: roomValue" : "outside: roomValue"]
		}
		let taken = ((hallReceives ? ["outside: hallValue"] : []) + roomArguments).joined(separator: ", ")
		var statements = ["let roomValue = \(prefix)Outside(\"room\")"]
		if hallReceives {
			statements.append("let hallValue = \(prefix)Outside(\"hall\")")
		}
		statements += ["let hall = \(prefix)Hall.mock(\(taken))", "let room = hall.room\(draw.hallEdge.step)"]
		var reads = [("room.outside", "room"), ("room.desk.outside", "room")]
		if draw.hallDeclaration != .nothing {
			let name = hallReceives ? "hall" : "room"
			reads += [("hall.outside", name), ("hall.desk.outside", name)]
		}
		if draw.guestEdge != nil {
			statements.append("let guest = hall.guest.instantiate(\(prefix)Outside(\"guest\"))")
			reads += [("guest.outside", "guest"), ("guest.desk.outside", "guest"), ("guest.room.outside", "room"), ("guest.room.desk.outside", "room")]
		}
		let loftArgument = draw.attic.loftReceivesValue ? "outside: \(prefix)Outside(\"loft\")" : ""
		let nextLobby = "gate\(draw.lobby.gateEdge.step).lobby\(draw.lobby.lobbyEdge.step)"
		return [
			probe("hall", statements, reads),
			probe("annex", ["let annex = \(prefix)Annex.mock(outside: \(prefix)Outside(\"annex\"))", "let room = annex.room\(draw.annexEdge.step)"], [("room.outside", "annex"), ("room.desk.outside", "annex")]),
			probe(
				"lobby",
				["let lobby = \(prefix)Lobby.mock(outside: \(prefix)Outside(\"lobby\"))", "let second = lobby.\(nextLobby)", "let third = second.\(nextLobby)"],
				[("lobby.outside", "lobby"), ("second.outside", "lobby"), ("third.outside", "lobby")],
			),
			.init(
				name: "loft",
				expression: "{ () -> String in let loft = \(prefix)Loft.mock(\(loftArgument)); let attic = loft.attic\(draw.attic.edge.step); let note = attic.note\(draw.attic.noteEdge.step); return [attic.outside, note.outside].map { $0?.name ?? \"nil\" }.joined(separator: \" \") }()",
				expected: "nil nil",
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "unprovided mock value seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
