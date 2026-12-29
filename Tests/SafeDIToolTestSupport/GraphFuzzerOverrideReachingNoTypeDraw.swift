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

/// The mocks of `Home` over a loop of types, in which `Desk`, and `Shelf` beside the loop, instantiate a badge only if available
/// that nothing in the module builds. They are listed cell by cell rather than drawn by seed.
///
/// The mock offers an override of the badge exactly where some type gets what a test sets, as SafeDI 2.4.6 does: a type that a
/// `Sendable` wrapper builds gets `nil`. So a desk gets the badge unless `Home` holds it in a `Sendable` wrapper, or the loop
/// builds it again through a type that a thread-safe builder makes and `Home` holds the first one by value or lazily. The shelf
/// gets it always.
///
/// Every type’s name starts with `O<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - How `Home` holds the desk: by value, or in any of the four wrappers.
/// - Whether the builder that closes the loop is a `Sendable` one.
/// - Whether that builder builds the desk itself or a door that instantiates it.
/// - Whether that builder has the badge’s label.
/// - Whether `Home` builds a shelf.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - A loop that closes through a lazy wrapper: SafeDI refuses it, since the desk that opens the loop is not built yet.
/// - A public mock: it takes a builder for the badge instead of an entry (`MockInlinePlaces`).
/// - `Home` instantiating the badge itself, and two mocks over one loop: `SafeDIToolMockOverrideReachingNoTypeTests` holds them.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerOverrideReachingNoTypeDraw {
	/// How `Home` holds the desk.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case lazy
		case sendableBuilder
		case sendableLazy

		func typeName(of desk: String) -> String {
			switch self {
			case .value: desk
			case .builder: "Instantiator<\(desk)>"
			case .lazy: "LazilyInstantiated<\(desk)>"
			case .sendableBuilder: "SendableInstantiator<\(desk)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(desk)>"
			}
		}

		/// What reads the desk of `home.desk`.
		var read: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			case .lazy, .sendableLazy: ".instance"
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		let desk: Form
		let closesThroughSendableBuilder: Bool
		/// Whether the builder that closes the loop builds a door, which instantiates the desk.
		let hasDoor: Bool
		let builderHasBadgesLabel: Bool
		let hasShelf: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"O\(number)_"
		}

		var deskGetsBadge: Bool {
			switch desk {
			case .value, .lazy: !(closesThroughSendableBuilder && hasDoor)
			case .builder: true
			case .sendableBuilder, .sendableLazy: false
			}
		}
	}

	static let cells: [Cell] = Form.allCases.enumerated().flatMap { index, desk in
		(0..<32).map { choices -> Cell in
			Cell(
				number: 32 * index + choices,
				desk: desk,
				closesThroughSendableBuilder: choices & 1 != 0,
				hasDoor: choices & 2 != 0,
				builderHasBadgesLabel: choices & 4 != 0,
				hasShelf: choices & 8 != 0,
				isReversed: choices & 16 != 0,
			)
		}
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
		let badge: Member = ("@Instantiated(onlyIfAvailable: true)", "badge", "\(prefix)Badge?")
		let builder = "\(cell.closesThroughSendableBuilder ? "Sendable" : "")Instantiator<\(prefix)\(cell.hasDoor ? "Door" : "Desk")>"
		var home: [Member] = [("@Instantiated", "desk", cell.desk.typeName(of: "\(prefix)Desk"))]
		if cell.hasShelf {
			home.append(("@Instantiated", "shelf", "\(prefix)Shelf"))
		}
		var declarations = [
			"import SafeDI\n",
			"public final class \(prefix)Badge: Sendable {\n    public init() {}\n}\n",
			declaration("Home", macro: "@Instantiable(generateMock: true)", home),
			declaration("Desk", [badge, ("@Instantiated", "drawer", "\(prefix)Drawer")]),
			declaration("Drawer", [("@Instantiated", cell.builderHasBadgesLabel ? "badge" : "opener", builder)]),
		]
		if cell.hasDoor {
			declarations.append(declaration("Door", [("@Instantiated", "desk", "\(prefix)Desk")]))
		}
		if cell.hasShelf {
			declarations.append(declaration("Shelf", [badge]))
		}
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// Whether `mock()` offers an override of the badge, and, where it does, whether a desk and the shelf hold what a test sets.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let isOffered = cell.deskGetsBadge || cell.hasShelf
		let offered = GraphFuzzerTemplateDraw.ProbePath(
			name: "badge offered",
			expression: "String(describing: Mirror(reflecting: \(prefix)Home.SafeDIOverrides()).children.contains { $0.label == \"badge\" })",
			expected: "\(isOffered)",
		)
		guard isOffered else { return [offered] }
		let opened = "desk.drawer.\(cell.builderHasBadgesLabel ? "badge" : "opener").instantiate()\(cell.hasDoor ? ".desk" : "")"
		return [
			offered,
			.init(
				name: "badge set",
				expression: "{ () -> String in let mine = \(prefix)Badge(); let home = \(prefix)Home.mock(safeDIOverrides: .init(badge: mine)); let desk = home.desk\(cell.desk.read); return [desk.badge === mine || \(opened).badge === mine\(cell.hasShelf ? ", home.shelf.badge === mine" : "")].map { \"\\($0)\" }.joined(separator: \" \") }()",
				expected: "\(cell.deskGetsBadge)\(cell.hasShelf ? " true" : "")",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "an override that reaches no type, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
