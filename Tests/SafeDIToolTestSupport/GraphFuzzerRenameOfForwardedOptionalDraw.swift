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

import Testing

/// Mocks of `Screen`, which is forwarded an optional lamp, where a type beneath renames that lamp as the optional it is
/// (`ofType: Lamp?.self`) and `Desk` renames it as a lamp (`ofType: Lamp.self`), so that the mock takes an override too. They
/// are listed cell by cell rather than drawn by seed.
///
/// A public mock hands `Shelf`’s rename of the optional what `Screen` is forwarded, as an app does, also where a test passes the
/// override; so did SafeDI 2.4.6. An ordinary mock of 2.4.6 hands it the override, and so does this one. `Shelf`’s own receive of
/// the lamp and `Desk` get the override in both, or else what `Screen` is forwarded. Where a type of a loop around `Shelf`
/// declares the lamp itself, 2.4.6 enters the loop with the override for every type in it, and so does this one.
///
/// Every type’s name starts with `R<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Whether the mock is public.
/// - What stands between `Screen` and `Shelf`: nothing, `Hall` by value, by a builder or by a `SendableInstantiator`, or a `Hall`
///   that is forwarded a lamp of its own, which every type beneath it gets. Or a `Hall` in a loop with `Garage`, which
///   instantiates the lamp only if available in some of these ways: nothing builds one. An `Instantiator` or a
///   `SendableInstantiator` enters the loop, and either closes it.
/// - Whether `Shelf` receives the lamp under its own label too.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - A lamp forwarded lazily: 2.4.6’s public mock doesn’t compile there, and `Lamp?` renames none of it.
/// - A rename of the optional that isn’t only if available: the mock then takes a required lamp, as an app needs one.
/// - A rename beneath a type that instantiates the lamp only if available: that type’s own `nil` is the nearest. So the later
///   rounds of the loop aren’t judged.
/// - A loop that instantiates the lamp, entered through the one kind of builder and closed through the other. SafeDI 2.4.6 enters
///   a loop with the override only through a property that the loop has too, of the same label and type, and otherwise hands the
///   first round’s rename what `Screen` is forwarded. This one hands it the override in both, a known difference.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerRenameOfForwardedOptionalDraw {
	/// What stands between `Screen` and `Shelf`.
	enum Way: Equatable {
		case direct
		case hall
		case hallBuilder
		case sendableHallBuilder
		case hallForwardedItsOwnLamp
		case loop(isEnteredBySendable: Bool, isClosedBySendable: Bool)
		case loopThatDeclaresLamp(buildsHallBySendable: Bool)

		static let all: [Way] = [.direct, .hall, .hallBuilder, .sendableHallBuilder, .hallForwardedItsOwnLamp]
			+ [false, true].flatMap { isEntered in [false, true].map { .loop(isEnteredBySendable: isEntered, isClosedBySendable: $0) } }
			+ [false, true].map { .loopThatDeclaresLamp(buildsHallBySendable: $0) }

		var declaresLampInLoop: Bool {
			switch self {
			case .loopThatDeclaresLamp: true
			case .direct, .hall, .hallBuilder, .sendableHallBuilder, .hallForwardedItsOwnLamp, .loop: false
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		let isPublic: Bool
		let way: Way
		let shelfReceivesLamp: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"R\(number)_"
		}
	}

	static let cells: [Cell] = [false, true].flatMap { isPublic in
		Way.all.flatMap { way in
			[false, true].flatMap { shelfReceivesLamp in
				[false, true].map { isReversed in
					(isPublic: isPublic, way: way, shelfReceivesLamp: shelfReceivesLamp, isReversed: isReversed)
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, isPublic: choices.isPublic, way: choices.way, shelfReceivesLamp: choices.shelfReceivesLamp, isReversed: choices.isReversed)
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// The only module of `cell`.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			let members = cell.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let lamp = "\(prefix)Lamp"
		let forwardedLamp: Member = ("@Forwarded", "lamp", "\(lamp)?")
		let shelf: Member = ("@Instantiated", "shelf", "\(prefix)Shelf")
		let shelfsLamps: [Member] = [("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp)?.self, onlyIfAvailable: true)", "outerLamp", "\(lamp)?")]
			+ (cell.shelfReceivesLamp ? [("@Received(onlyIfAvailable: true)", "lamp", "\(lamp)?")] : [])
		func hallBuilder(isSendable: Bool) -> Member {
			("@Instantiated", "hallBuilder", "\(isSendable ? "Sendable" : "")Instantiator<\(prefix)Hall>")
		}
		let garageBuilder: Member = ("@Instantiated", "garageBuilder", "Instantiator<\(prefix)Garage>")
		let (screensMember, hallsMembers): (Member, [Member]) = switch cell.way {
		case .direct: (shelf, [])
		case .hall: (("@Instantiated", "hall", "\(prefix)Hall"), [shelf])
		case .hallBuilder: (hallBuilder(isSendable: false), [shelf])
		case .sendableHallBuilder: (hallBuilder(isSendable: true), [shelf])
		case .hallForwardedItsOwnLamp: (hallBuilder(isSendable: false), [forwardedLamp, shelf])
		case let .loop(isEnteredBySendable, _): (hallBuilder(isSendable: isEnteredBySendable), [shelf, garageBuilder])
		case let .loopThatDeclaresLamp(buildsHallBySendable): (hallBuilder(isSendable: buildsHallBySendable), [shelf, garageBuilder])
		}
		let garagesMembers: [Member] = switch cell.way {
		case .direct, .hall, .hallBuilder, .sendableHallBuilder, .hallForwardedItsOwnLamp: []
		case let .loop(_, isClosedBySendable): [hallBuilder(isSendable: isClosedBySendable)]
		case let .loopThatDeclaresLamp(buildsHallBySendable): [hallBuilder(isSendable: buildsHallBySendable), ("@Instantiated(onlyIfAvailable: true)", "lamp", "\(lamp)?")]
		}
		let declarations = [
			"""
			import SafeDI

			public final class \(lamp): Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			declaration("Screen", macro: "@Instantiable(generateMock: \(cell.isPublic ? ".public" : "true"))", [
				forwardedLamp,
				("@Instantiated", "desk", "\(prefix)Desk"),
				screensMember,
			]),
			declaration("Desk", [("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp).self, onlyIfAvailable: true)", "readingLamp", "\(lamp)?")]),
			declaration("Shelf", shelfsLamps),
		] + (hallsMembers.isEmpty ? [] : [declaration("Hall", hallsMembers)]) + (garagesMembers.isEmpty ? [] : [declaration("Garage", garagesMembers)])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// The lamps that `Desk` and `Shelf` hold, without the test’s lamp and with it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let shelf = switch cell.way {
		case .direct: "shelf"
		case .hall: "hall.shelf"
		case .hallBuilder, .sendableHallBuilder, .loop, .loopThatDeclaresLamp: "hallBuilder.instantiate().shelf"
		case .hallForwardedItsOwnLamp: "hallBuilder.instantiate(\(prefix)Lamp(\"hall’s\")).shelf"
		}
		let reads = (["desk.readingLamp", "\(shelf).outerLamp"] + (cell.shelfReceivesLamp ? ["\(shelf).lamp"] : [])).map { "screen.\($0)?.name ?? \"nil\"" }
		let isBeneathOwnLamp = cell.way == .hallForwardedItsOwnLamp
		return [(forwarded: "forwarded", isSet: false), (forwarded: "forwarded", isSet: true), (forwarded: nil, isSet: true)].map { forwarded, isSet in
			let set = "lamp_\(prefix)Lamp: \(prefix)Lamp(\"set\")"
			let arguments = ["lamp: \(forwarded.map { "\(prefix)Lamp(\"\($0)\")" } ?? "nil")"] + (isSet ? [cell.isPublic ? set : "safeDIOverrides: .init(\(set))"] : [])
			let forwardedName = forwarded ?? "nil"
			let override = isSet ? "set" : forwardedName
			let expected = [
				override,
				isBeneathOwnLamp ? "hall’s" : cell.isPublic && !cell.way.declaresLampInLoop ? forwardedName : override,
			] + (cell.shelfReceivesLamp ? [isBeneathOwnLamp ? "hall’s" : override] : [])
			return .init(
				name: "\(forwardedName) forwarded, \(isSet ? "lamp set" : "no lamp set")",
				expression: "{ () -> String in let screen = \(prefix)Screen.mock(\(arguments.joined(separator: ", "))); return [\(reads.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: expected.joined(separator: " "),
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "rename of a forwarded optional, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
