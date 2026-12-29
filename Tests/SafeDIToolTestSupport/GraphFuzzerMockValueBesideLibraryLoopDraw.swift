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

/// The mocks of `Harbor`, which fills the place of `Kit`’s `Queue`, where `Harbor`’s `Desk` opens `Queue` again and
/// instantiates a `window` only if available that nothing in the app’s modules builds. They are listed cell by cell rather than
/// drawn by seed.
///
/// A test sets the window in one mock. Each cell reads it in three rounds: the `Desk` of the mock itself, and the ones that the
/// next two `Queue`s lead to. The first one holds the test’s window. The later ones hold it too, except in two
/// kinds of cell, where they hold `nil`, as SafeDI 2.4.6 gives in every later round. In one a thread-safe function builds them:
/// that function can’t capture a value a test sets. In the other `Harbor`’s public mock takes the window as a parameter, a
/// builder for a place, which only the first round fills. Without a window set, every round holds `nil`.
///
/// Every type’s name starts with `H<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Which mock the test calls: `Harbor`’s own, its public one, or the one of `Jetty`, which builds `Harbor` in the same module
///   or calls `Harbor`’s public mock from another.
/// - How `Desk` holds `Queue`: in a builder or in a `Sendable` one.
/// - Whether `Harbor` builds `Desk` itself or a type between them does.
/// - Whether `Desk` reads the window itself alone or a `Lens` beneath it receives it too.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - `Desk` holds `Queue` by value or lazily: SafeDI refuses a loop without a builder.
/// - `Queue`’s initializer is public: the mocks then build `Queue` themselves and don’t call its public mock.
/// - A `window` that some type builds: `GraphFuzzerPublicMockValueInLoopDraw` draws it.
/// - The integrations apart: `SafeDIToolMockValueBeforeLibraryLoopTests` holds one mock of each.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerMockValueBesideLibraryLoopDraw {
	/// Which mock the test calls.
	enum Caller: CaseIterable, Equatable {
		case itself
		case itselfByPublicMock
		case aboveInItsModule
		case aboveInAnotherModule
	}

	struct Cell: Equatable {
		let number: Int
		let caller: Caller
		/// Whether `Desk` holds `Queue`, which leads round, in a `Sendable` builder.
		let isSendable: Bool
		/// Whether `Quay`, which `Harbor` builds, builds `Desk`.
		let isBeneathQuay: Bool
		let hasLens: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"H\(number)_"
		}
	}

	static let cells: [Cell] = Caller.allCases.flatMap { caller in
		[false, true].flatMap { isSendable in
			[false, true].flatMap { isBeneathQuay in
				[false, true].flatMap { hasLens in
					[false, true].map { isReversed in
						(caller: caller, isSendable: isSendable, isBeneathQuay: isBeneathQuay, hasLens: hasLens, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, caller: choices.caller, isSendable: choices.isSendable, isBeneathQuay: choices.isBeneathQuay, hasLens: choices.hasLens, isReversed: choices.isReversed)
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// The modules of `cell`: `Kit`, `Harbors` above it, and `App` above both where `Jetty` stands in a module of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ members: [Member]) -> String {
			let members = cell.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable, \(conformances)@unchecked Sendable {
			    \(initializerAccess)init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let queue: Member = ("@Instantiated", "queueBuilder", "\(cell.isSendable ? "Sendable" : "")Instantiator<\(prefix)Queue>")
		let mockOfHarbor = switch cell.caller {
		case .itself: ", generateMock: true"
		case .itselfByPublicMock, .aboveInAnotherModule: ", generateMock: .public"
		case .aboveInItsModule: ""
		}
		let kit = [
			"""
			import SafeDI

			public protocol \(prefix)Beacon: AnyObject, Sendable {}
			public protocol \(prefix)Window: AnyObject, Sendable {}
			public final class \(prefix)Pane: \(prefix)Window {
			    public init() {}
			}

			""",
			declaration("Queue", macro: "@Instantiable(generateDependencyTree: true, generateMock: .public)", initializerAccess: "", [("@Instantiated", "beacon", "any \(prefix)Beacon")]),
		]
		let desk: Member = ("@Instantiated", "desk", "\(prefix)Desk")
		let harbors = [
			"import Kit\nimport SafeDI\n",
			declaration("Harbor", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Beacon).self]\(mockOfHarbor))", conformances: "\(prefix)Beacon, ", [cell.isBeneathQuay ? ("@Instantiated", "quay", "\(prefix)Quay") : desk]),
			declaration("Desk", [queue, ("@Instantiated(onlyIfAvailable: true)", "window", "(any \(prefix)Window)?")] + (cell.hasLens ? [("@Instantiated", "lens", "\(prefix)Lens")] : [])),
		]
			+ (cell.isBeneathQuay ? [declaration("Quay", [desk])] : [])
			+ (cell.hasLens ? [declaration("Lens", [("@Received(onlyIfAvailable: true)", "window", "(any \(prefix)Window)?")])] : [])
		let jetty = declaration("Jetty", macro: "@Instantiable(generateMock: true)", [("@Instantiated", "harbor", "\(prefix)Harbor")])
		let jettyInHarbors: [String]
		let app: [ModuleFixture]
		switch cell.caller {
		case .itself, .itselfByPublicMock:
			jettyInHarbors = []
			app = []
		case .aboveInItsModule:
			jettyInHarbors = [jetty]
			app = []
		case .aboveInAnotherModule:
			jettyInHarbors = []
			app = [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": "import Harbors\nimport Kit\nimport SafeDI\n\n\(jetty)"], dependencies: ["Kit", "Harbors"])]
		}
		return [
			ModuleFixture(name: "Kit", packageName: "kitpackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "Harbors", packageName: "harborspackage", swiftFileContentByFilePath: ["Harbors.swift": (harbors + jettyInHarbors).joined(separator: "\n")], dependencies: ["Kit"]),
		] + app
	}

	/// The windows that the `Desk` of each of the first three rounds holds, and its `Lens` where it has one, without the test’s
	/// window and with it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let (mock, argument) = switch cell.caller {
		case .itself: ("let harbor = \(prefix)Harbor", "safeDIOverrides: .init(window: pane)")
		case .itselfByPublicMock: ("let harbor = \(prefix)Harbor", "h\(cell.number)_WindowOptionalBuilder: { pane }")
		case .aboveInItsModule, .aboveInAnotherModule: ("let harbor = \(prefix)Jetty", "safeDIOverrides: .init(window: pane)")
		}
		let harborOfMock = switch cell.caller {
		case .itself, .itselfByPublicMock: ""
		case .aboveInItsModule, .aboveInAnotherModule: ".harbor"
		}
		let deskOfHarbor = cell.isBeneathQuay ? "quay.desk" : "desk"
		let readsOfDesk = ["window"] + (cell.hasLens ? ["lens.window"] : [])
		let laterRoundsHoldWindow = !cell.isSendable && cell.caller != .itselfByPublicMock
		func expected(isSet: Bool) -> String {
			(0..<3).flatMap { round in
				readsOfDesk.map { _ in isSet && (round == 0 || laterRoundsHoldWindow) ? "the test’s" : "nil" }
			}.joined(separator: ", ")
		}
		return [
			(name: "no window set", argument: "", expected: expected(isSet: false)),
			(name: "window set", argument: argument, expected: expected(isSet: true)),
		].map { name, argument, expected in
			.init(
				name: name,
				expression: "{ () -> String in let pane = \(prefix)Pane(); \(mock).mock(\(argument))\(harborOfMock); let desk0 = harbor.\(deskOfHarbor); let desk1 = (desk0.queueBuilder.instantiate().beacon as! \(prefix)Harbor).\(deskOfHarbor); let desk2 = (desk1.queueBuilder.instantiate().beacon as! \(prefix)Harbor).\(deskOfHarbor); return [\((0..<3).flatMap { round in readsOfDesk.map { "desk\(round).\($0)" } }.joined(separator: ", "))].map { $0 == nil ? \"nil\" : $0 === pane ? \"the test’s\" : \"another\" }.joined(separator: \", \") }()",
				expected: expected,
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "mock value beside a library's loop, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
