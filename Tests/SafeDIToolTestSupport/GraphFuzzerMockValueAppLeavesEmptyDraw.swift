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

/// The mocks of `Home` that a finished app sits beside: each cell reads the same places of `Top`’s `Home` and of `Home.mock`,
/// and the mock hands on a value exactly where the app does. They are listed cell by cell rather than drawn by seed.
///
/// `Home` gets a `tone` and leads round a loop. On its way, `Side` builds a `Panel` first and a `tone` of its own beside it, and
/// `Live`, inside that panel, takes a `tone` only if one is available. Where `Side`’s tone needs the panel, it can’t exist yet
/// when the panel is built, so `Live` holds `nil`, and `Home`’s tone is hidden from it. A mock that hands `Home`’s tone on there
/// shows a test a value that its app never has.
///
/// Every type’s name starts with `E<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Where the mock stands: beside the app’s root in one module, internal or public, or public in a library beneath the app.
/// - How the loop goes on: through builders, through a lazy `Queue`, or through a `Sendable` builder of `Reader`.
/// - Whether `Side` requires its tone or takes it only if available.
/// - Whether `Side`’s tone needs the panel, so that it is made after it, or nothing, so that `Live` gets it.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - `Side` holds its tone as the concrete `SideTone`: SafeDI refuses the app and the mock, since that `tone` hides the one that
///   `Live` asks for.
/// - An internal mock in a library: the app’s module can’t call it, and it is generated as in one module.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerMockValueAppLeavesEmptyDraw {
	/// Where the mock of `Home` stands.
	enum Placement: CaseIterable, Equatable {
		case internalInApp
		case publicInApp
		case publicInLibrary
	}

	/// How the loop that leads back to `Panel` goes on.
	enum Loop: CaseIterable, Equatable {
		case builders
		case lazyQueue
		case sendableReader
	}

	struct Cell: Equatable {
		let number: Int
		let placement: Placement
		let loop: Loop
		/// Whether `Side` takes its tone only if one is available.
		let isOptional: Bool
		/// Whether `Side`’s tone receives the panel, so that it is made after it.
		let isMadeAfterPanel: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"E\(number)_"
		}
	}

	static let cells: [Cell] = Placement.allCases.flatMap { placement in
		Loop.allCases.flatMap { loop in
			[false, true].flatMap { isOptional in
				[false, true].flatMap { isMadeAfterPanel in
					[false, true].map { isReversed in
						(placement: placement, loop: loop, isOptional: isOptional, isMadeAfterPanel: isMadeAfterPanel, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, placement: choices.placement, loop: choices.loop, isOptional: choices.isOptional, isMadeAfterPanel: choices.isMadeAfterPanel, isReversed: choices.isReversed)
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// The modules of `cell`: `App`, and `Library` beneath it where the mock stands in a library.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", conformances: String = "", body: String = "", _ members: [Member]) -> String {
			let members = cell.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable, \(conformances)@unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())\(body)}

			"""
		}
		let queue: Member = switch cell.loop {
		case .builders, .sendableReader: ("@Instantiated", "queueBuilder", "Instantiator<\(prefix)Queue>")
		case .lazyQueue: ("@Instantiated", "queueLazy", "LazilyInstantiated<\(prefix)Queue>")
		}
		let reader: Member = switch cell.loop {
		case .builders, .lazyQueue: ("@Instantiated", "readerBuilder", "Instantiator<\(prefix)Reader>")
		case .sendableReader: ("@Instantiated", "readerBuilder", "SendableInstantiator<\(prefix)Reader>")
		}
		let toneOfSide: Member = cell.isOptional
			? ("@Instantiated(onlyIfAvailable: true)", "tone", "(any \(prefix)Toned)?")
			: ("@Instantiated", "tone", "any \(prefix)Toned")
		let mockOfHome = switch cell.placement {
		case .internalInApp: "true"
		case .publicInApp, .publicInLibrary: ".public"
		}
		let home = [
			"""
			import SafeDI

			public protocol \(prefix)Beacon: Sendable {}
			public protocol \(prefix)Detecting: Sendable {}
			public protocol \(prefix)Toned: Sendable {
			    var owner: String { get }
			}

			public final class \(prefix)HomeTone: \(prefix)Toned {
			    public init() {}
			    public let owner = "home’s"
			}

			""",
			declaration("Loader", [queue]),
			declaration("Panel", [("@Instantiated", "harbor", "any \(prefix)Beacon")]),
			declaration("SideTone", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Toned).self])", conformances: "\(prefix)Toned, ", body: "    public let owner = \"side’s\"\n", cell.isMadeAfterPanel ? [("@Received", "panel", "\(prefix)Panel")] : []),
			declaration("Side", [("@Instantiated", "panel", "\(prefix)Panel"), toneOfSide]),
			declaration("Queue", [("@Instantiated", "panel", "\(prefix)Panel"), ("@Instantiated", "side", "\(prefix)Side")]),
			declaration("Reader", [("@Instantiated", "loaderBuilder", "Instantiator<\(prefix)Loader>"), ("@Instantiated(onlyIfAvailable: true)", "detecting", "(any \(prefix)Detecting)?")]),
			declaration("Harbor", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Beacon).self])", conformances: "\(prefix)Beacon, ", [reader]),
			declaration("Live", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detecting).self])", conformances: "\(prefix)Detecting, ", [("@Received(onlyIfAvailable: true)", "tone", "(any \(prefix)Toned)?")]),
			declaration("Home", macro: "@Instantiable(generateMock: \(mockOfHome))", [("@Forwarded", "tone", "any \(prefix)Toned"), ("@Instantiated", "harbor", "\(prefix)Harbor")]),
		]
		let top = declaration("Top", macro: "@Instantiable(isRoot: true)", [("@Instantiated", "homeBuilder", "Instantiator<\(prefix)Home>")])
		switch cell.placement {
		case .internalInApp, .publicInApp:
			return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (home + [top]).joined(separator: "\n")])]
		case .publicInLibrary:
			return [
				ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": home.joined(separator: "\n")]),
				ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": "import Library\nimport SafeDI\n\n\(top)"], dependencies: ["Library"]),
			]
		}
	}

	/// The tones that five `Live`s hold, in the finished app and in the mock: the first one, the next ones inside the panels of
	/// `Queue` and of `Side`, and one more round after each of these two.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let queue = switch cell.loop {
		case .builders, .sendableReader: "queueBuilder.instantiate()"
		case .lazyQueue: "queueLazy.instance"
		}
		let expected = (["home’s", "home’s"] + Array(repeating: cell.isMadeAfterPanel ? "nil" : "side’s", count: 3)).joined(separator: ", ")
		return [
			(name: "the finished app", home: "\(prefix)Top().homeBuilder.instantiate(\(prefix)HomeTone())"),
			(name: "the mock", home: "\(prefix)Home.mock(tone: \(prefix)HomeTone())"),
		].map { name, home in
			.init(
				name: name,
				expression: "{ () -> String in let queue = { (reader: \(prefix)Reader) in reader.loaderBuilder.instantiate().\(queue) }; let reader = { (panel: \(prefix)Panel) in (panel.harbor as! \(prefix)Harbor).readerBuilder.instantiate() }; let first = \(home).harbor.readerBuilder.instantiate(); let inPanel = reader(queue(first).panel); let inSide = reader(queue(first).side.panel); return [first, inPanel, inSide, reader(queue(inSide).panel), reader(queue(inPanel).side.panel)].map { ($0.detecting as! \(prefix)Live).tone?.owner ?? \"nil\" }.joined(separator: \", \") }()",
				expected: expected,
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "mock value its app leaves empty, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
