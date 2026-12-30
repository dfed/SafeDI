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
/// A mock hands `Shelf`’s rename of the optional what `Screen` is forwarded, as an app does, also where a test passes the
/// override. So did a public mock of SafeDI 2.4.6; its ordinary mock handed over the override, but in some loops. `Shelf`’s own
/// receive of the lamp and `Desk` get the override, or else what `Screen` is forwarded. Where a type of a loop around `Shelf`
/// declares the lamp itself, 2.4.6 enters the loop with the override for every type in it, where an app and this mock don’t.
///
/// Every type’s name starts with `R<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Whether the mock is public.
/// - What stands between `Screen` and `Shelf`: nothing, `Hall` by value, by a builder or by a `SendableInstantiator`, or a `Hall`
///   that is forwarded a lamp of its own, which every type beneath it gets. Or a `Hall` in a loop with `Garage`, which
///   instantiates the lamp only if available in one of the ways: nothing builds one. Or that loop with `SendableInstantiator`s,
///   or entered at the `Garage` that instantiates the lamp only if available, where `Shelf`’s rename gets `nil`, as in an app.
///   `Shelf`’s own receive gets the override there in an ordinary mock, as in 2.4.6, and `nil` in a public one, as in an app.
/// - Whether `Shelf` receives the lamp under its own label too.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - A lamp forwarded lazily: 2.4.6’s public mock doesn’t compile there, and `Lamp?` renames none of it.
/// - A rename of the optional that isn’t only if available: the mock then takes a required lamp, as an app needs one.
/// - The loop’s later rounds, beneath a type that instantiates the lamp only if available: every type gets `nil` there, which
///   `SafeDIToolMockForwardedOptionalOverrideTests` tests.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerRenameOfForwardedOptionalDraw {
	/// What stands between `Screen` and `Shelf`.
	enum Way: CaseIterable, Equatable {
		case direct
		case hall
		case hallBuilder
		case sendableHallBuilder
		case hallForwardedItsOwnLamp
		case loop
		case loopThatDeclaresLamp
		case loopEnteredAtTypeThatDeclaresLamp
		case sendableLoop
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
		Way.allCases.flatMap { way in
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
		let (screensMember, hallsMembers): (Member, [Member]) = switch cell.way {
		case .direct: (shelf, [])
		case .hall: (("@Instantiated", "hall", "\(prefix)Hall"), [shelf])
		case .hallBuilder: (("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>"), [shelf])
		case .sendableHallBuilder: (("@Instantiated", "hallBuilder", "SendableInstantiator<\(prefix)Hall>"), [shelf])
		case .hallForwardedItsOwnLamp: (("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>"), [forwardedLamp, shelf])
		case .loop, .loopThatDeclaresLamp: (("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>"), [shelf, ("@Instantiated", "garageBuilder", "Instantiator<\(prefix)Garage>")])
		case .loopEnteredAtTypeThatDeclaresLamp: (("@Instantiated", "garage", "\(prefix)Garage"), [shelf, ("@Instantiated", "garageBuilder", "Instantiator<\(prefix)Garage>")])
		case .sendableLoop: (("@Instantiated", "hallBuilder", "SendableInstantiator<\(prefix)Hall>"), [shelf, ("@Instantiated", "garageBuilder", "SendableInstantiator<\(prefix)Garage>")])
		}
		let garagesMembers: [Member] = switch cell.way {
		case .direct, .hall, .hallBuilder, .sendableHallBuilder, .hallForwardedItsOwnLamp: []
		case .loop, .sendableLoop: [("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>")]
		case .loopThatDeclaresLamp, .loopEnteredAtTypeThatDeclaresLamp: [("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>"), ("@Instantiated(onlyIfAvailable: true)", "lamp", "\(lamp)?")]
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
		case .hallBuilder, .sendableHallBuilder, .loop, .loopThatDeclaresLamp, .sendableLoop: "hallBuilder.instantiate().shelf"
		case .loopEnteredAtTypeThatDeclaresLamp: "garage.hallBuilder.instantiate().shelf"
		case .hallForwardedItsOwnLamp: "hallBuilder.instantiate(\(prefix)Lamp(\"hall’s\")).shelf"
		}
		let reads = (["desk.readingLamp", "\(shelf).outerLamp"] + (cell.shelfReceivesLamp ? ["\(shelf).lamp"] : [])).map { "screen.\($0)?.name ?? \"nil\"" }
		let isBeneathOwnLamp = cell.way == .hallForwardedItsOwnLamp
		let isBeneathOwnNil = cell.way == .loopEnteredAtTypeThatDeclaresLamp
		return [(forwarded: "forwarded", isSet: false), (forwarded: "forwarded", isSet: true), (forwarded: nil, isSet: true)].map { forwarded, isSet in
			let set = "lamp_\(prefix)Lamp: \(prefix)Lamp(\"set\")"
			let arguments = ["lamp: \(forwarded.map { "\(prefix)Lamp(\"\($0)\")" } ?? "nil")"] + (isSet ? [cell.isPublic ? set : "safeDIOverrides: .init(\(set))"] : [])
			let forwardedName = forwarded ?? "nil"
			let override = isSet ? "set" : forwardedName
			let expected = [
				override,
				isBeneathOwnLamp ? "hall’s" : isBeneathOwnNil ? "nil" : forwardedName,
			] + (cell.shelfReceivesLamp ? [isBeneathOwnLamp ? "hall’s" : isBeneathOwnNil && (cell.isPublic || !isSet) ? "nil" : override] : [])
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
