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
@testable import SafeDIToolTestSupport

/// An app of one or more modules whose mocks build library types (`generateDependencyTree: true`) or types of another
/// module inline, with a program that prints what the mocks build. The tests of `SafeDIToolMockLibraryTypes…Tests` share
/// these apps.
struct MockLibraryTypesApplication: Sendable {
	/// The order of each type's properties, by which 2.4.6 and later choose where a mock cuts a loop.
	enum PropertyOrder: CaseIterable, CustomTestStringConvertible {
		/// Each type's properties in the order the app declares them.
		case declared
		/// Each type's properties in the other order.
		case reversed

		var testDescription: String {
			switch self {
			case .declared: "declared"
			case .reversed: "reversed"
			}
		}

		/// The arguments of a mock's configuration, which stand in the order of the type's properties.
		func arranged(_ arguments: String...) -> String {
			switch self {
			case .declared: arguments.joined(separator: ", ")
			case .reversed: arguments.reversed().joined(separator: ", ")
			}
		}
	}

	struct Module: Sendable {
		let name: String
		let dependencies: [String]
		/// The module's types, in one file.
		let types: String
	}

	let modules: [Module]
	/// The body of a `main.swift` that calls the mocks, with `describe` in scope.
	let program: @Sendable (PropertyOrder) -> String

	func moduleFixtures(order: PropertyOrder) -> [ModuleFixture] {
		modules.map { module in
			let types = switch order {
			case .declared: module.types
			case .reversed: Self.reversingProperties(of: module.types)
			}
			return ModuleFixture(
				name: module.name,
				packageName: "Shop",
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Types.swift": "import SafeDI\n" + types + "\n"],
				dependencies: module.dependencies,
			)
		}
	}

	func program(order: PropertyOrder) -> String {
		Self.describer + "\n\n" + program(order)
	}

	/// The application with every property labeled `label`, and what its program calls it by, labeled `newLabel`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func relabeling(_ label: String, as newLabel: String) -> Self {
		@Sendable
		func relabeled(_ code: String) -> String {
			// Without `.simple`, `self.label` is one word.
			code.replacing(try! Regex(#"\b\#(label)\b"#).wordBoundaryKind(.simple), with: newLabel)
		}
		return Self(
			modules: modules.map { Module(name: $0.name, dependencies: $0.dependencies, types: relabeled($0.types)) },
			program: { [program] in relabeled(program($0)) },
		)
	}

	/// Turns each run of property lines around. A type's initializer keeps its order, as when a user moves the
	/// properties alone.
	private static func reversingProperties(of types: String) -> String {
		var lines = [Substring]()
		var properties = [Substring]()
		for line in types.split(separator: "\n", omittingEmptySubsequences: false) {
			if ["    @Instantiated", "    @Received", "    @Forwarded", "    let "].contains(where: line.hasPrefix) {
				properties.append(line)
			} else {
				lines += properties.reversed()
				properties = []
				lines.append(line)
			}
		}
		return lines.joined(separator: "\n")
	}

	/// The first part of every program.
	private static let describer = #"""
	/// A builder or lazy value `describe` opens. A forwarded property is handed `"forwarded"`.
	protocol Opened { func opened() -> Any }
	func handed<Forwarded>(_: Forwarded.Type) -> Forwarded { (() as? Forwarded) ?? ("forwarded" as! Forwarded) }
	extension Instantiator: Opened { func opened() -> Any { instantiate(handed(T.ForwardedProperties.self)) } }
	extension SendableInstantiator: Opened { func opened() -> Any { instantiate(handed(T.ForwardedProperties.self)) } }
	extension ErasedInstantiator: Opened { func opened() -> Any { instantiate(handed(ForwardedProperties.self)) } }
	extension SendableErasedInstantiator: Opened { func opened() -> Any { instantiate(handed(ForwardedProperties.self)) } }
	extension LazilyInstantiated: Opened { func opened() -> Any { instance } }

	/// Prints what `value` holds, a line per instance: its type, its number in the order this call meets instances, its plain
	/// values, and beneath it what its properties hold, sorted by label. A builder is called, up to `rounds` builders deep. An
	/// instance met again is printed by its number alone.
	@MainActor func describe(_ title: String, _ value: Any, rounds: Int = 3) {
	    var met = [AnyObject]()
	    func describe(_ label: String, _ value: Any, indent: String, rounds: Int) {
	        var value = value
	        while Mirror(reflecting: value).displayStyle == .optional, let wrapped = Mirror(reflecting: value).children.first {
	            value = wrapped.value
	        }
	        if let builder = value as? any Opened {
	            if rounds > 0 {
	                describe(label + "()", builder.opened(), indent: indent, rounds: rounds - 1)
	            }
	            return
	        }
	        let object = value as AnyObject
	        if let number = met.firstIndex(where: { $0 === object }) {
	            print("\(indent)\(label): \(type(of: value)) \(number + 1) again")
	            return
	        }
	        met.append(object)
	        let children = Mirror(reflecting: value).children.filter { $0.label?.hasPrefix("$") != true }.map { (label: $0.label ?? "", value: $0.value) }.sorted { $0.label < $1.label }
	        func plain(_ value: Any) -> String? {
	            switch value {
	            case let value as String: value
	            case let value as Int: "\(value)"
	            default: Mirror(reflecting: value).displayStyle == .optional && Mirror(reflecting: value).children.isEmpty ? "nil" : nil
	            }
	        }
	        print("\(indent)\(label): \(type(of: value)) \(met.count)" + children.compactMap { child in plain(child.value).map { " \(child.label)=\($0)" } }.joined())
	        for child in children where plain(child.value) == nil {
	            describe(child.label, child.value, indent: indent + "  ", rounds: rounds)
	        }
	    }
	    describe(title, value, indent: "", rounds: rounds)
	}
	"""#

	// MARK: Apps

	static let plainType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable
			public final class Gauge: Instantiable {
			    public init(needle: Needle, limit: Int = 4) {
			        self.needle = needle
			        self.limit = limit
			    }
			    @Instantiated let needle: Needle
			    let limit: Int
			}

			@Instantiable
			public final class Needle: Instantiable {
			    public init(color: String = "red") {
			        self.color = color
			    }
			    let color: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(gauge: Gauge, name: String = "panel") {
			        self.gauge = gauge
			        self.name = name
			    }
			    @Instantiated let gauge: Gauge
			    let name: String
			}

			@Instantiable
			public final class Board: Instantiable {
			    public init(gauge: Gauge, name: String = "board") {
			        self.gauge = gauge
			        self.name = name
			    }
			    @Instantiated let gauge: Gauge
			    let name: String
			}

			@MainActor
			@Instantiable(generateMock: true)
			public final class Deck: Instantiable {
			    public init(boardBuilder: SendableInstantiator<Board>, panel: Panel) {
			        self.boardBuilder = boardBuilder
			        self.panel = panel
			    }
			    @Instantiated let boardBuilder: SendableInstantiator<Board>
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			public final class Feed: Instantiable {
			    public init(boardBuilder: SendableInstantiator<Board>, gauge: Gauge) {
			        self.boardBuilder = boardBuilder
			        self.gauge = gauge
			    }
			    @Instantiated let boardBuilder: SendableInstantiator<Board>
			    @Instantiated let gauge: Gauge
			}
			"""#),
		],
		program: { order in #"""
		describe("Panel.mock", Panel.mock())
		describe("Panel.mock, name P, gauge 7, needle blue", Panel.mock(name: "P", safeDIOverrides: .init(gauge: .init(needle: .init(color: "blue"), limit: 7))))
		describe("Deck.mock", Deck.mock())
		describe("Deck.mock, board B, its gauge 8, panel's gauge 9", Deck.mock(safeDIOverrides: .init(\#(order.arranged(#"boardBuilder: .init(gauge: .init(needle: .init(color: "green"), limit: 8), name: "B")"#, #"panel: .init(gauge: .init(limit: 9))"#)))))
		describe("Deck.mock, board's gauge custom", Deck.mock(safeDIOverrides: .init(boardBuilder: .init(gauge: .init(limit: 3) { needle, limit in Gauge(needle: needle, limit: limit * 100) }))))
		describe("Feed.mock", Feed.mock())
		describe("Feed.mock, board's gauge 5, gauge 6", Feed.mock(safeDIOverrides: .init(\#(order.arranged(#"boardBuilder: .init(gauge: .init(limit: 5))"#, #"gauge: .init(needle: .init(color: "white"), limit: 6)"#)))))
		"""# },
	)

	static let libraryType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Gallery: Instantiable {
			    public init(theme: Theme, frame: Frame, pictureBuilder: Instantiator<Picture>, name: String = "gallery") {
			        self.theme = theme
			        self.frame = frame
			        self.pictureBuilder = pictureBuilder
			        self.name = name
			    }
			    @Received let theme: Theme
			    @Instantiated let frame: Frame
			    @Instantiated let pictureBuilder: Instantiator<Picture>
			    let name: String
			}

			@Instantiable
			public final class Theme: Instantiable {
			    public init(color: String = "red") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable
			public final class Frame: Instantiable {
			    public init(theme: Theme, width: Int = 2) {
			        self.theme = theme
			        self.width = width
			    }
			    @Received let theme: Theme
			    let width: Int
			}

			@Instantiable
			public final class Picture: Instantiable {
			    public init(title: String, frame: Frame, theme: Theme, scale: Int = 1) {
			        self.title = title
			        self.frame = frame
			        self.theme = theme
			        self.scale = scale
			    }
			    @Forwarded let title: String
			    @Received let frame: Frame
			    @Received let theme: Theme
			    let scale: Int
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Museum: Instantiable {
			    public init(theme: Theme, gallery: Gallery) {
			        self.theme = theme
			        self.gallery = gallery
			    }
			    @Instantiated let theme: Theme
			    @Instantiated let gallery: Gallery
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(theme: Theme, gallery: Gallery, name: String = "hall") {
			        self.theme = theme
			        self.gallery = gallery
			        self.name = name
			    }
			    @Instantiated let theme: Theme
			    @Instantiated let gallery: Gallery
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Tour: Instantiable {
			    public init(hallBuilder: SendableInstantiator<Hall>) {
			        self.hallBuilder = hallBuilder
			    }
			    @Instantiated let hallBuilder: SendableInstantiator<Hall>
			}

			@MainActor
			@Instantiable(generateMock: true)
			public final class Visit: Instantiable {
			    public init(hallBuilder: SendableInstantiator<Hall>, theme: Theme, gallery: Gallery) {
			        self.hallBuilder = hallBuilder
			        self.theme = theme
			        self.gallery = gallery
			    }
			    @Instantiated let hallBuilder: SendableInstantiator<Hall>
			    @Instantiated let theme: Theme
			    @Instantiated let gallery: Gallery
			}
			"""#),
		],
		program: { order in #"""
		describe("Museum.mock", Museum.mock())
		describe("Museum.mock, theme blue, gallery G, frame 7, picture 3", Museum.mock(safeDIOverrides: .init(theme: .init(color: "blue"), gallery: .init(frame: .init(width: 7), pictureBuilder: .init(scale: 3), name: "G"))))
		describe("Tour.mock", Tour.mock())
		describe("Tour.mock, hall H, its theme green, its gallery's frame 8", Tour.mock(safeDIOverrides: .init(hallBuilder: .init(theme: .init(color: "green"), gallery: .init(frame: .init(width: 8)), name: "H"))))
		describe("Visit.mock", Visit.mock())
		describe("Visit.mock, theme blue, gallery's frame 5, the hall's gallery V", Visit.mock(safeDIOverrides: .init(\#(order.arranged(#"hallBuilder: .init(gallery: .init(name: "V"))"#, #"theme: .init(color: "blue"), gallery: .init(frame: .init(width: 5))"#)))))
		describe("Tour.mock, gallery custom", Tour.mock(safeDIOverrides: .init(hallBuilder: .init(gallery: .init(name: "C") { theme, frame, pictureBuilder, name in Gallery(theme: theme, frame: frame, pictureBuilder: pictureBuilder, name: "custom " + name) }))))
		"""# },
	)

	static let ownLibraryType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Catalog: Instantiable {
			    public init(theme: Theme, shelf: Shelf, pageBuilder: SendableInstantiator<Page>, name: String = "catalog") {
			        self.theme = theme
			        self.shelf = shelf
			        self.pageBuilder = pageBuilder
			        self.name = name
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			    let name: String
			}

			@Instantiable
			public final class Theme: Instantiable, Sendable {
			    public init(color: String = "red") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable(generateMock: true)
			public final class Shelf: Instantiable {
			    public init(theme: Theme, width: Int = 2) {
			        self.theme = theme
			        self.width = width
			    }
			    @Received let theme: Theme
			    let width: Int
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(theme: Theme, shelf: Shelf, number: Int = 1) {
			        self.theme = theme
			        self.shelf = shelf
			        self.number = number
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    let number: Int
			}

			@Instantiable(generateMock: true)
			public final class Stand: Instantiable {
			    public init(catalog: Catalog, name: String = "stand") {
			        self.catalog = catalog
			        self.name = name
			    }
			    @Instantiated let catalog: Catalog
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Market: Instantiable {
			    public init(theme: Theme, stand: Stand) {
			        self.theme = theme
			        self.stand = stand
			    }
			    @Instantiated let theme: Theme
			    @Instantiated let stand: Stand
			}

			@Instantiable(generateMock: true)
			public final class Fair: Instantiable {
			    public init(theme: Theme, stand: Stand, standBuilder: SendableInstantiator<Stand>) {
			        self.theme = theme
			        self.stand = stand
			        self.standBuilder = standBuilder
			    }
			    @Instantiated let theme: Theme
			    @Instantiated let stand: Stand
			    @Instantiated let standBuilder: SendableInstantiator<Stand>
			}
			"""#),
		],
		program: { order in #"""
		describe("Catalog.mock", Catalog.mock())
		describe("Catalog.mock, name C, shelf 7, page 3 with shelf 8", Catalog.mock(name: "C", safeDIOverrides: .init(\#(order.arranged(#"shelf: .init(width: 7)"#, #"pageBuilder: .init(shelf: .init(width: 8), number: 3)"#)))))
		describe("Stand.mock, catalog K", Stand.mock(safeDIOverrides: .init(catalog: .init(name: "K"))))
		describe("Market.mock", Market.mock())
		describe("Market.mock, theme blue, catalog M, its page 4", Market.mock(safeDIOverrides: .init(theme: .init(color: "blue"), stand: .init(catalog: .init(pageBuilder: .init(number: 4), name: "M"), name: "S"))))
		describe("Fair.mock", Fair.mock())
		describe("Fair.mock, built stand's catalog B, its shelf 9, stand's catalog A", Fair.mock(safeDIOverrides: .init(\#(order.arranged(#"stand: .init(catalog: .init(name: "A"))"#, #"standBuilder: .init(catalog: .init(shelf: .init(width: 9), name: "B"))"#)))))
		describe("Fair.mock, built stand's catalog custom", Fair.mock(safeDIOverrides: .init(standBuilder: .init(catalog: .init(name: "X") { theme, shelf, pageBuilder, name in Catalog(theme: theme, shelf: shelf, pageBuilder: pageBuilder, name: "custom " + name) }))))
		"""# },
	)

	static let libraryTypeNotInTree = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Catalog: Instantiable {
			    public init(shelf: Shelf, name: String = "catalog") {
			        self.shelf = shelf
			        self.name = name
			    }
			    @Instantiated let shelf: Shelf
			    let name: String
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(width: Int = 2) {
			        self.width = width
			    }
			    let width: Int
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(presenter: Presenter, name: String = "screen") {
			        self.presenter = presenter
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Presenter: Instantiable {
			    public init(storeBuilder: Instantiator<Store>, cell: Cell, name: String = "presenter") {
			        self.storeBuilder = storeBuilder
			        self.cell = cell
			        self.name = name
			    }
			    @Instantiated let storeBuilder: Instantiator<Store>
			    @Instantiated let cell: Cell
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Store: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    let name: String
			}

			@Instantiable
			public final class Cell: Instantiable {
			    public init(text: String = "cell") {
			        self.text = text
			    }
			    let text: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock())
		describe("Screen.mock, name R, presenter P, store S, cell T", Screen.mock(name: "R", safeDIOverrides: .init(presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"cell: .init(text: "T")"#)), name: "P"))))
		describe("Presenter.mock, name R, store S", Presenter.mock(name: "R", safeDIOverrides: .init(storeBuilder: .init(name: "S"))))
		describe("Store.mock, name R, screen C", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(name: "C"))))
		"""# },
	)

	static let loopLibraryType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(presenter: Presenter, cell: Cell, name: String = "screen") {
			        self.presenter = presenter
			        self.cell = cell
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    @Instantiated let cell: Cell
			    let name: String
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Presenter: Instantiable {
			    public init(cell: Cell, storeBuilder: Instantiator<Store>, badge: Badge, name: String = "presenter") {
			        self.cell = cell
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Received let cell: Cell
			    @Instantiated let storeBuilder: Instantiator<Store>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Store: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    let name: String
			}

			@Instantiable
			public final class Cell: Instantiable {
			    public init(text: String = "cell") {
			        self.text = text
			    }
			    let text: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(cell: Cell, count: Int = 1) {
			        self.cell = cell
			        self.count = count
			    }
			    @Received let cell: Cell
			    let count: Int
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P"))), rounds: 6)
		describe("Screen.mock, store S, badge 5, cell T", Screen.mock(name: "R", safeDIOverrides: .init(cell: .init(text: "T"), presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#))))), rounds: 6)
		describe("Presenter.mock, name R", Presenter.mock(name: "R"), rounds: 6)
		describe("Presenter.mock, store S, its screen C, badge 5", Presenter.mock(name: "R", safeDIOverrides: .init(\#(order.arranged(#"storeBuilder: .init(screenBuilder: .init(name: "C"), name: "S")"#, #"badge: .init(count: 5)"#)))), rounds: 6)
		describe("Store.mock, name R, screen C, its cell T", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(cell: .init(text: "T"), name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { cell, storeBuilder, badge, name in Presenter(cell: cell, storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let loopLibraryTypeThreadSafe = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable, Sendable {
			    public init(presenter: Presenter, cell: Cell, name: String = "screen") {
			        self.presenter = presenter
			        self.cell = cell
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    @Instantiated let cell: Cell
			    let name: String
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Presenter: Instantiable, Sendable {
			    public init(cell: Cell, storeBuilder: SendableInstantiator<Store>, badge: Badge, name: String = "presenter") {
			        self.cell = cell
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Received let cell: Cell
			    @Instantiated let storeBuilder: SendableInstantiator<Store>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Store: Instantiable, Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    let name: String
			}

			@Instantiable
			public final class Cell: Instantiable, Sendable {
			    public init(text: String = "cell") {
			        self.text = text
			    }
			    let text: String
			}

			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(cell: Cell, count: Int = 1) {
			        self.cell = cell
			        self.count = count
			    }
			    @Received let cell: Cell
			    let count: Int
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P"))), rounds: 6)
		describe("Screen.mock, store S, badge 5, cell T", Screen.mock(name: "R", safeDIOverrides: .init(cell: .init(text: "T"), presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#))))), rounds: 6)
		describe("Presenter.mock, name R", Presenter.mock(name: "R"), rounds: 6)
		describe("Presenter.mock, store S, its screen C, badge 5", Presenter.mock(name: "R", safeDIOverrides: .init(\#(order.arranged(#"storeBuilder: .init(screenBuilder: .init(name: "C"), name: "S")"#, #"badge: .init(count: 5)"#)))), rounds: 6)
		describe("Store.mock, name R, screen C, its cell T", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(cell: .init(text: "T"), name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { cell, storeBuilder, badge, name in Presenter(cell: cell, storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let loopLibraryTypeBeneathThreadSafe = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: true)
			public final class Stage: Instantiable {
			    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "stage") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable, Sendable {
			    public init(presenter: Presenter, cell: Cell, name: String = "screen") {
			        self.presenter = presenter
			        self.cell = cell
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    @Instantiated let cell: Cell
			    let name: String
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Presenter: Instantiable, Sendable {
			    public init(cell: Cell, storeBuilder: SendableInstantiator<Store>, badge: Badge, name: String = "presenter") {
			        self.cell = cell
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Received let cell: Cell
			    @Instantiated let storeBuilder: SendableInstantiator<Store>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Store: Instantiable, Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    let name: String
			}

			@Instantiable
			public final class Cell: Instantiable, Sendable {
			    public init(text: String = "cell") {
			        self.text = text
			    }
			    let text: String
			}

			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(cell: Cell, count: Int = 1) {
			        self.cell = cell
			        self.count = count
			    }
			    @Received let cell: Cell
			    let count: Int
			}
			"""#),
		],
		program: { _ in #"""
		describe("Stage.mock", Stage.mock(), rounds: 6)
		describe("Stage.mock, screen C, its cell own", Stage.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(cell: .init(text: "own"), name: "C"))), rounds: 6)
		"""# },
	)

	static let loopOtherModulePlainType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Storing: AnyObject {}

			@Instantiable
			public final class Presenter: Instantiable {
			    public init(storeBuilder: ErasedInstantiator<(), any Storing>, badge: Badge, name: String = "presenter") {
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Store") let storeBuilder: ErasedInstantiator<(), any Storing>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(presenter: Presenter, name: String = "screen") {
			        self.presenter = presenter
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Storing.self], generateMock: true)
			public final class Store: Storing, Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P, store S, badge 5", Screen.mock(name: "R", safeDIOverrides: .init(presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#)), name: "P"))), rounds: 6)
		describe("Store.mock", Store.mock(), rounds: 6)
		describe("Store.mock, name R, screen C", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { storeBuilder, badge, name in Presenter(storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let loopOtherModulePlainTypeThreadSafe = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Storing: AnyObject, Sendable {}

			@Instantiable
			public final class Presenter: Instantiable, Sendable {
			    public init(storeBuilder: SendableErasedInstantiator<(), any Storing>, badge: Badge, name: String = "presenter") {
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Store") let storeBuilder: SendableErasedInstantiator<(), any Storing>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable, Sendable {
			    public init(presenter: Presenter, name: String = "screen") {
			        self.presenter = presenter
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Storing.self], generateMock: true)
			public final class Store: Storing, Instantiable, Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P, store S, badge 5", Screen.mock(name: "R", safeDIOverrides: .init(presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#)), name: "P"))), rounds: 6)
		describe("Store.mock", Store.mock(), rounds: 6)
		describe("Store.mock, name R, screen C", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { storeBuilder, badge, name in Presenter(storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let loopOtherModuleLibraryType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Storing: AnyObject {}

			@Instantiable(generateDependencyTree: true)
			public final class Presenter: Instantiable {
			    public init(storeBuilder: ErasedInstantiator<(), any Storing>, badge: Badge, name: String = "presenter") {
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Store") let storeBuilder: ErasedInstantiator<(), any Storing>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(presenter: Presenter, name: String = "screen") {
			        self.presenter = presenter
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Storing.self], generateMock: true)
			public final class Store: Storing, Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P, store S, badge 5", Screen.mock(name: "R", safeDIOverrides: .init(presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#)), name: "P"))), rounds: 6)
		describe("Store.mock", Store.mock(), rounds: 6)
		describe("Store.mock, name R, screen C", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { storeBuilder, badge, name in Presenter(storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let loopOtherModuleLibraryTypeThreadSafe = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Storing: AnyObject, Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Presenter: Instantiable, Sendable {
			    public init(storeBuilder: SendableErasedInstantiator<(), any Storing>, badge: Badge, name: String = "presenter") {
			        self.storeBuilder = storeBuilder
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Store") let storeBuilder: SendableErasedInstantiator<(), any Storing>
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable, Sendable {
			    public init(presenter: Presenter, name: String = "screen") {
			        self.presenter = presenter
			        self.name = name
			    }
			    @Instantiated let presenter: Presenter
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Storing.self], generateMock: true)
			public final class Store: Storing, Instantiable, Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>, name: String = "store") {
			        self.screenBuilder = screenBuilder
			        self.name = name
			    }
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock(), rounds: 6)
		describe("Screen.mock, presenter P, store S, badge 5", Screen.mock(name: "R", safeDIOverrides: .init(presenter: .init(\#(order.arranged(#"storeBuilder: .init(name: "S")"#, #"badge: .init(count: 5)"#)), name: "P"))), rounds: 6)
		describe("Store.mock", Store.mock(), rounds: 6)
		describe("Store.mock, name R, screen C", Store.mock(name: "R", safeDIOverrides: .init(screenBuilder: .init(name: "C"))), rounds: 6)
		describe("Screen.mock, presenter custom", Screen.mock(safeDIOverrides: .init(presenter: .init(name: "P") { storeBuilder, badge, name in Presenter(storeBuilder: storeBuilder, badge: badge, name: "custom " + name) })), rounds: 6)
		"""# },
	)

	static let libraryRootActor = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public actor Catalog: Instantiable {
			    public init(theme: Theme, shelf: Shelf, pageBuilder: SendableInstantiator<Page>, name: String = "catalog") {
			        self.theme = theme
			        self.shelf = shelf
			        self.pageBuilder = pageBuilder
			        self.name = name
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			    let name: String
			}

			@Instantiable
			public final class Theme: Instantiable, Sendable {
			    public init(color: String = "red") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable
			public final class Shelf: Instantiable, Sendable {
			    public init(theme: Theme, width: Int = 2) {
			        self.theme = theme
			        self.width = width
			    }
			    @Received let theme: Theme
			    let width: Int
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(theme: Theme, shelf: Shelf, number: Int = 1) {
			        self.theme = theme
			        self.shelf = shelf
			        self.number = number
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    let number: Int
			}

			@Instantiable(generateMock: true)
			public final class Kiosk: Instantiable {
			    public init(catalogBuilder: SendableInstantiator<Catalog>, theme: Theme) {
			        self.catalogBuilder = catalogBuilder
			        self.theme = theme
			    }
			    @Instantiated let catalogBuilder: SendableInstantiator<Catalog>
			    @Instantiated let theme: Theme
			}
			"""#),
		],
		program: { order in #"""
		describe("Catalog.mock", Catalog.mock())
		describe("Catalog.mock, name C, shelf 7, page 3 with shelf 8", Catalog.mock(name: "C", safeDIOverrides: .init(\#(order.arranged(#"shelf: .init(width: 7)"#, #"pageBuilder: .init(shelf: .init(width: 8), number: 3)"#)))))
		describe("Kiosk.mock", Kiosk.mock())
		describe("Kiosk.mock, theme blue, catalog K, its page 4", Kiosk.mock(safeDIOverrides: .init(theme: .init(color: "blue"), catalogBuilder: .init(pageBuilder: .init(number: 4), name: "K"))))
		"""# },
	)

	static let libraryRootThreadSafe = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@MainActor
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Catalog: Instantiable {
			    public init(theme: Theme, shelf: Shelf, pageBuilder: SendableInstantiator<Page>, name: String = "catalog") {
			        self.theme = theme
			        self.shelf = shelf
			        self.pageBuilder = pageBuilder
			        self.name = name
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			    let name: String
			}

			@Instantiable
			public final class Theme: Instantiable, Sendable {
			    public init(color: String = "red") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(theme: Theme, width: Int = 2) {
			        self.theme = theme
			        self.width = width
			    }
			    @Received let theme: Theme
			    let width: Int
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(theme: Theme, shelf: Shelf, noteBuilder: Instantiator<Note>, number: Int = 1) {
			        self.theme = theme
			        self.shelf = shelf
			        self.noteBuilder = noteBuilder
			        self.number = number
			    }
			    @Received let theme: Theme
			    @Instantiated let shelf: Shelf
			    @Instantiated let noteBuilder: Instantiator<Note>
			    let number: Int
			}

			@Instantiable
			public final class Note: Instantiable {
			    public init(text: String, shelf: Shelf, size: Int = 6) {
			        self.text = text
			        self.shelf = shelf
			        self.size = size
			    }
			    @Forwarded let text: String
			    @Received let shelf: Shelf
			    let size: Int
			}

			@MainActor
			@Instantiable(generateMock: true)
			public final class Kiosk: Instantiable {
			    public init(catalog: Catalog, theme: Theme) {
			        self.catalog = catalog
			        self.theme = theme
			    }
			    @Instantiated let catalog: Catalog
			    @Instantiated let theme: Theme
			}
			"""#),
		],
		program: { order in #"""
		describe("Catalog.mock", Catalog.mock())
		describe("Catalog.mock, name C, shelf 7, page 3 with shelf 8, note 9", Catalog.mock(name: "C", safeDIOverrides: .init(\#(order.arranged(#"shelf: .init(width: 7)"#, #"pageBuilder: .init(shelf: .init(width: 8), noteBuilder: .init(size: 9), number: 3)"#)))))
		describe("Kiosk.mock, theme blue, catalog K, its page 4", Kiosk.mock(safeDIOverrides: .init(theme: .init(color: "blue"), catalog: .init(pageBuilder: .init(number: 4), name: "K"))))
		"""# },
	)

	static let oneHiddenBeside = Self(
		modules: [
			Module(name: "Cards", dependencies: [], types: #"""
			@Instantiable
			public final class Card: Instantiable {
			    public init(name: String = "card") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			public final class Tray: Instantiable {
			    public init(name: String = "tray") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			final class Badge: Instantiable {
			    init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Labels", dependencies: [], types: #"""
			@Instantiable
			public final class Label: Instantiable {
			    public init(badge: Badge, name: String = "label") {
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(text: String = "b") {
			        self.text = text
			    }
			    let text: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Cards", "Labels"], types: #"""
			import Cards
			import Labels

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(card: Card, label: Label) {
			        self.card = card
			        self.label = label
			    }
			    @Instantiated let card: Card
			    @Instantiated let label: Label
			}

			@Instantiable(generateMock: true)
			public final class Shelf: Instantiable {
			    public init(label: Label, badge: Badge) {
			        self.label = label
			        self.badge = badge
			    }
			    @Instantiated let label: Label
			    @Instantiated let badge: Badge
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock())
		describe("Screen.mock, card C, label's badge T", Screen.mock(safeDIOverrides: .init(\#(order.arranged(#"card: .init(name: "C")"#, #"label: .init(badge: .init(text: "T"))"#)))))
		describe("Shelf.mock, badge T", Shelf.mock(safeDIOverrides: .init(badge: .init(text: "T"))))
		"""# },
	)

	static let handWrittenMocks = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    public init(clock: Clock, service: any Serving, name: String = "panel") {
			        self.clock = clock
			        self.service = service
			        self.name = name
			    }
			    @Instantiated let clock: Clock
			    @Instantiated let service: any Serving
			    let name: String
			}

			@Instantiable
			public final class Clock: Instantiable {
			    public init(battery: Battery, name: String = "clock") {
			        self.battery = battery
			        self.name = name
			    }
			    @Instantiated let battery: Battery
			    let name: String
			    #if DEBUG
			    public static func mock(battery: Battery, name: String = "mock clock") -> Clock {
			        Clock(battery: battery, name: "made by mock, " + name)
			    }
			    #endif
			}

			@Instantiable
			public final class Battery: Instantiable {
			    public init(charge: Int = 100) {
			        self.charge = charge
			    }
			    let charge: Int
			}

			public protocol Serving: AnyObject {}

			@Instantiable(fulfillingAdditionalTypes: [Serving.self], mockOnly: true)
			public final class FakeService: Serving {
			    public init(tag: String) {
			        self.tag = tag
			    }
			    public static func mock(tag: String = "fake") -> FakeService {
			        FakeService(tag: "made by mock, " + tag)
			    }
			    let tag: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Desk: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			public final class Room: Instantiable {
			    public init(panelBuilder: SendableInstantiator<Panel>, clock: Clock) {
			        self.panelBuilder = panelBuilder
			        self.clock = clock
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			    @Instantiated let clock: Clock
			}
			"""#),
		],
		program: { order in #"""
		describe("Desk.mock", Desk.mock())
		describe("Desk.mock, clock N, battery 7, fake T", Desk.mock(safeDIOverrides: .init(panel: .init(\#(order.arranged(#"clock: .init(battery: .init(charge: 7), name: "N")"#, #"service: .init(tag: "T")"#))))))
		describe("Room.mock", Room.mock())
		describe("Room.mock, panel's clock N, clock K", Room.mock(safeDIOverrides: .init(\#(order.arranged(#"panelBuilder: .init(clock: .init(name: "N"))"#, #"clock: .init(name: "K")"#)))))
		"""# },
	)

	static let buildsLoopEnteredThreadSafeElsewhere = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: true)
			public final class Stage: Instantiable {
			    public init(dock: Dock, name: String = "stage") {
			        self.dock = dock
			        self.name = name
			    }
			    @Instantiated let dock: Dock
			    let name: String
			}

			@Instantiable
			public final class Dock: Instantiable {
			    public init(clock: SendableLazilyInstantiated<Clock>, rowBuilder: SendableInstantiator<Row>, screen: Screen, name: String = "dock") {
			        self.clock = clock
			        self.rowBuilder = rowBuilder
			        self.screen = screen
			        self.name = name
			    }
			    @Instantiated let clock: SendableLazilyInstantiated<Clock>
			    @Instantiated let rowBuilder: SendableInstantiator<Row>
			    @Instantiated let screen: Screen
			    let name: String
			}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(clock: LazilyInstantiated<Clock>, row: Row, name: String = "screen") {
			        self.clock = clock
			        self.row = row
			        self.name = name
			    }
			    @Instantiated let clock: LazilyInstantiated<Clock>
			    @Instantiated let row: Row
			    let name: String
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(clock: Clock, dockBuilder: Instantiator<Dock>, name: String = "row") {
			        self.clock = clock
			        self.dockBuilder = dockBuilder
			        self.name = name
			    }
			    @Received let clock: Clock
			    @Instantiated let dockBuilder: Instantiator<Dock>
			    let name: String
			}

			@Instantiable
			public final class Clock: Instantiable, Sendable {
			    public init(name: String = "clock") {
			        self.name = name
			    }
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Stage.mock", Stage.mock(), rounds: 2)
		describe("Stage.mock, dock's clock D", Stage.mock(name: "R", safeDIOverrides: .init(dock: .init(clock: .init(name: "D")))), rounds: 2)
		"""# },
	)

	static let buildsLoopOtherModule = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable
			public final class Dock: Instantiable {
			    public init(clock: SendableLazilyInstantiated<Clock>, rowBuilder: SendableInstantiator<Row>, screen: Screen, name: String = "dock") {
			        self.clock = clock
			        self.rowBuilder = rowBuilder
			        self.screen = screen
			        self.name = name
			    }
			    @Instantiated let clock: SendableLazilyInstantiated<Clock>
			    @Instantiated let rowBuilder: SendableInstantiator<Row>
			    @Instantiated let screen: Screen
			    let name: String
			}

			@Instantiable
			public final class Screen: Instantiable {
			    public init(clock: LazilyInstantiated<Clock>, row: Row, name: String = "screen") {
			        self.clock = clock
			        self.row = row
			        self.name = name
			    }
			    @Instantiated let clock: LazilyInstantiated<Clock>
			    @Instantiated let row: Row
			    let name: String
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(clock: Clock, dockBuilder: Instantiator<Dock>, name: String = "row") {
			        self.clock = clock
			        self.dockBuilder = dockBuilder
			        self.name = name
			    }
			    @Received let clock: Clock
			    @Instantiated let dockBuilder: Instantiator<Dock>
			    let name: String
			}

			@Instantiable
			public final class Clock: Instantiable, Sendable {
			    public init(name: String = "clock") {
			        self.name = name
			    }
			    let name: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Stage: Instantiable {
			    public init(dock: Dock, name: String = "stage") {
			        self.dock = dock
			        self.name = name
			    }
			    @Instantiated let dock: Dock
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Stage.mock", Stage.mock(), rounds: 2)
		describe("Stage.mock, dock's clock D", Stage.mock(name: "R", safeDIOverrides: .init(dock: .init(clock: .init(name: "D")))), rounds: 2)
		"""# },
	)

	/// `Leaf` instantiates a `Lamp` nothing in the module builds. The mock of the library type `Hall` builds `Leaf` with a plain
	/// builder alone, and the mock of `Screen` with a thread-safe builder and with a plain one.
	static let valueNothingBuildsBeneathPlainAndThreadSafeBuilders = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Lamp: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(leafBuilder: SendableInstantiator<Leaf>, spareBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			        self.spareBuilder = spareBuilder
			    }
			    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
			    @Instantiated let spareBuilder: Instantiator<Leaf>
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Hall: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }
			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}
			"""#),
		],
		program: { _ in #"""
		describe("Screen.mock", Screen.mock(lamp: Lamp(name: "screen")))
		describe("Hall.mock", Hall.mock(lampBuilder: { Lamp(name: "hall") }))
		"""# },
	)

	static let publicMockBeneathValueOnlyThreadSafeBuilderTakes = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Wick: AnyObject, Sendable { var name: String { get } }

			public protocol Light: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Deck: Instantiable, Sendable {
			    init(light: any Light, gear: Gear) {
			        self.light = light
			        self.gear = gear
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    @Instantiated let gear: Gear
			}

			@Instantiable(generateMock: .public)
			public final class Dock: Instantiable, Sendable {
			    init(light: any Light, gear: Gear) {
			        self.light = light
			        self.gear = gear
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    @Instantiated let gear: Gear
			}

			@Instantiable
			final class Gear: Instantiable, Sendable {
			    init() {}
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Light.self])
			public final class Beacon: Instantiable, Light, Sendable {
			    public init(wick: any Wick, deckAgain: SendableInstantiator<Deck>) {
			        self.wick = wick
			        self.deckAgain = deckAgain
			    }
			    @Instantiated(fulfilledByType: "Candle") let wick: any Wick
			    @Instantiated let deckAgain: SendableInstantiator<Deck>
			}
			"""#),
			Module(name: "App", dependencies: ["Feature", "Mid"], types: #"""
			import Feature
			import Mid

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(deck: Deck) {
			        self.deck = deck
			    }
			    @Instantiated let deck: Deck
			}

			@Instantiable(generateMock: true)
			public final class Fair: Instantiable {
			    public init(dock: Dock) {
			        self.dock = dock
			    }
			    @Instantiated let dock: Dock
			}
			"""#),
		],
		program: { _ in #"""
		final class Candle: Wick {
		    init(name: String) { self.name = name }
		    let name: String
		}
		describe("Screen.mock", Screen.mock(candle_WickSendableBuilder: { Candle(name: "screen") }), rounds: 2)
		describe("Fair.mock", Fair.mock(candle_WickBuilder: { Candle(name: "plain") }, candle_WickSendableBuilder: { Candle(name: "thread-safe") }), rounds: 2)
		"""# },
	)

	static let typeOutOfSightBuiltTwice = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Light: AnyObject, Sendable { var name: String { get } }

			@Instantiable
			public final class Deck: Instantiable {
			    public init(light: any Light, gaugeBuilder: Instantiator<Gauge>, name: String = "deck") {
			        self.light = light
			        self.gaugeBuilder = gaugeBuilder
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    @Instantiated let gaugeBuilder: Instantiator<Gauge>
			    let name: String
			}

			@Instantiable
			public final class Gauge: Instantiable {
			    public init(light: any Light, name: String = "gauge") {
			        self.light = light
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Bridge: Instantiable {
			    public init(deckBuilder: Instantiator<Deck>, gauge: Gauge, name: String = "bridge") {
			        self.deckBuilder = deckBuilder
			        self.gauge = gauge
			        self.name = name
			    }
			    @Instantiated let deckBuilder: Instantiator<Deck>
			    @Instantiated let gauge: Gauge
			    let name: String
			}

			@Instantiable(generateDependencyTree: true)
			public final class Shed: Instantiable {
			    public init(name: String = "shed") {
			        self.name = name
			    }
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		final class Flare: Light { init(name: String) { self.name = name }; let name: String }
		describe("Bridge.mock", Bridge.mock(light: Flare(name: "F")), rounds: 3)
		describe("Bridge.mock, deck D, its gauge G, gauge H", Bridge.mock(name: "R", light: Flare(name: "F"), safeDIOverrides: .init(\#(order.arranged(#"deckBuilder: .init(gaugeBuilder: .init(name: "G"), name: "D")"#, #"gauge: .init(name: "H")"#)))), rounds: 3)
		"""# },
	)

	static let typeOutOfSightOtherModule = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Light: AnyObject, Sendable { var name: String { get } }

			@Instantiable
			public final class Deck: Instantiable {
			    public init(light: any Light, gaugeBuilder: Instantiator<Gauge>, name: String = "deck") {
			        self.light = light
			        self.gaugeBuilder = gaugeBuilder
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    @Instantiated let gaugeBuilder: Instantiator<Gauge>
			    let name: String
			}

			@Instantiable
			public final class Gauge: Instantiable {
			    public init(light: any Light, name: String = "gauge") {
			        self.light = light
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    let name: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Bridge: Instantiable {
			    public init(deckBuilder: Instantiator<Deck>, gauge: Gauge, name: String = "bridge") {
			        self.deckBuilder = deckBuilder
			        self.gauge = gauge
			        self.name = name
			    }
			    @Instantiated let deckBuilder: Instantiator<Deck>
			    @Instantiated let gauge: Gauge
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		final class Flare: Light { init(name: String) { self.name = name }; let name: String }
		describe("Bridge.mock", Bridge.mock(light: Flare(name: "F")), rounds: 3)
		describe("Bridge.mock, deck D, its gauge G, gauge H", Bridge.mock(name: "R", light: Flare(name: "F"), safeDIOverrides: .init(\#(order.arranged(#"deckBuilder: .init(gaugeBuilder: .init(name: "G"), name: "D")"#, #"gauge: .init(name: "H")"#)))), rounds: 3)
		"""# },
	)

	static let typeOutOfSightLibraryRoot = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Light: AnyObject, Sendable { var name: String { get } }

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Deck: Instantiable {
			    public init(light: any Light, gaugeBuilder: Instantiator<Gauge>, gauge: Gauge, name: String = "deck") {
			        self.light = light
			        self.gaugeBuilder = gaugeBuilder
			        self.gauge = gauge
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    @Instantiated let gaugeBuilder: Instantiator<Gauge>
			    @Instantiated let gauge: Gauge
			    let name: String
			}

			@Instantiable
			public final class Gauge: Instantiable {
			    public init(light: any Light, name: String = "gauge") {
			        self.light = light
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Bridge: Instantiable {
			    public init(deck: Deck, name: String = "bridge") {
			        self.deck = deck
			        self.name = name
			    }
			    @Instantiated let deck: Deck
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		final class Flare: Light { init(name: String) { self.name = name }; let name: String }
		describe("Bridge.mock", Bridge.mock(light: Flare(name: "F")), rounds: 3)
		describe("Bridge.mock, deck D, its gauge G, built gauge H", Bridge.mock(name: "R", light: Flare(name: "F"), safeDIOverrides: .init(deck: .init(\#(order.arranged(#"gaugeBuilder: .init(name: "H")"#, #"gauge: .init(name: "G")"#)), name: "D"))), rounds: 3)
		describe("Deck.mock", Deck.mock(beacon_LightBuilder: { Flare(name: "F") }), rounds: 3)
		"""# },
	)

	static let loopBeneathThreadSafeBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Lobby: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, tableBuilder: SendableInstantiator<Table>, name: String = "lobby") {
			        self.menuBuilder = menuBuilder
			        self.tableBuilder = tableBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    @Instantiated let tableBuilder: SendableInstantiator<Table>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable, Sendable {
			    public init(tableBuilder: SendableInstantiator<Table>, name: String = "menu") {
			        self.tableBuilder = tableBuilder
			        self.name = name
			    }
			    @Received let tableBuilder: SendableInstantiator<Table>
			    let name: String
			}

			@Instantiable
			public final class Table: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Received let menuBuilder: SendableInstantiator<Menu>
			    let name: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Bar: Instantiable {
			    public init(lobbyBuilder: SendableInstantiator<Lobby>, name: String = "bar") {
			        self.lobbyBuilder = lobbyBuilder
			        self.name = name
			    }
			    @Instantiated let lobbyBuilder: SendableInstantiator<Lobby>
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Cafe: Instantiable {
			    public init(lobby: Lobby, lobbyBuilder: SendableInstantiator<Lobby>, name: String = "cafe") {
			        self.lobby = lobby
			        self.lobbyBuilder = lobbyBuilder
			        self.name = name
			    }
			    @Instantiated let lobby: Lobby
			    @Instantiated let lobbyBuilder: SendableInstantiator<Lobby>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Bar.mock", Bar.mock())
		describe("Bar.mock, lobby L, menu M, table T", Bar.mock(safeDIOverrides: .init(lobbyBuilder: .init(\#(order.arranged(#"menuBuilder: .init(name: "M")"#, #"tableBuilder: .init(name: "T")"#)), name: "L"))))
		describe("Cafe.mock, built lobby's menu B, lobby's menu A", Cafe.mock(safeDIOverrides: .init(\#(order.arranged(#"lobby: .init(menuBuilder: .init(name: "A"))"#, #"lobbyBuilder: .init(menuBuilder: .init(name: "B"))"#)))))
		"""# },
	)

	static let otherModuleTypeThatBuildsItself = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable
			public final class Menu: Instantiable {
			    public init(menuBuilder: Instantiator<Menu>, name: String = "menu") {
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: Instantiator<Menu>
			    let name: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable
			public final class Cafe: Instantiable {
			    public init(dishBuilder: SendableInstantiator<Menu>, cafeBuilder: Instantiator<Cafe>, name: String = "cafe") {
			        self.dishBuilder = dishBuilder
			        self.cafeBuilder = cafeBuilder
			        self.name = name
			    }
			    @Instantiated let dishBuilder: SendableInstantiator<Menu>
			    @Instantiated let cafeBuilder: Instantiator<Cafe>
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Lobby: Instantiable {
			    public init(menu: LazilyInstantiated<Menu>, cafeBuilder: Instantiator<Cafe>, name: String = "lobby") {
			        self.menu = menu
			        self.cafeBuilder = cafeBuilder
			        self.name = name
			    }
			    @Instantiated let menu: LazilyInstantiated<Menu>
			    @Instantiated let cafeBuilder: Instantiator<Cafe>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Lobby.mock", Lobby.mock())
		describe("Lobby.mock, menu M, cafe C, its dish D", Lobby.mock(name: "L", safeDIOverrides: .init(\#(order.arranged(#"menu: .init(name: "M")"#, #"cafeBuilder: .init(dishBuilder: .init(name: "D"), name: "C")"#)))))
		"""# },
	)

	static let publicLibraryMockReceivesBuilderOfItself = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Lobby: Instantiable {
			    public init(menuBuilder: SendableInstantiator<Menu>, lobbyBuilder: SendableInstantiator<Lobby>, name: String = "lobby") {
			        self.menuBuilder = menuBuilder
			        self.lobbyBuilder = lobbyBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    @Received let lobbyBuilder: SendableInstantiator<Lobby>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable {
			    public init(dishBuilder: Instantiator<Dish>, name: String = "menu") {
			        self.dishBuilder = dishBuilder
			        self.name = name
			    }
			    @Instantiated let dishBuilder: Instantiator<Dish>
			    let name: String
			}

			@Instantiable
			public final class Dish: Instantiable {
			    public init(name: String = "dish") {
			        self.name = name
			    }
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Lobby.mock", Lobby.mock())
		describe("Lobby.mock, name L, menu M, dish D", Lobby.mock(name: "L", safeDIOverrides: .init(menuBuilder: .init(dishBuilder: .init(name: "D"), name: "M"))))
		let passed = SendableInstantiator<Lobby> { fatalError() }
		print("lobby's builder:", Lobby.mock(lobbyBuilder: passed).lobbyBuilder === passed ? "passed" : "own")
		"""# },
	)

	static let publicMockAboveThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Cafe: Instantiable, Sendable {
			    public init(lobby: Lobby, name: String = "cafe") {
			        self.lobby = lobby
			        self.name = name
			    }
			    @Instantiated let lobby: Lobby
			    let name: String
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Lobby: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, tableBuilder: SendableInstantiator<Table>, name: String = "lobby") {
			        self.menuBuilder = menuBuilder
			        self.tableBuilder = tableBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    @Instantiated let tableBuilder: SendableInstantiator<Table>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable, Sendable {
			    public init(tableBuilder: SendableInstantiator<Table>, name: String = "menu") {
			        self.tableBuilder = tableBuilder
			        self.name = name
			    }
			    @Received let tableBuilder: SendableInstantiator<Table>
			    let name: String
			}

			@Instantiable
			public final class Table: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Received let menuBuilder: SendableInstantiator<Menu>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Cafe.mock", Cafe.mock())
		describe("Cafe.mock, lobby L, menu M, table T", Cafe.mock(name: "C", safeDIOverrides: .init(lobby: .init(\#(order.arranged(#"menuBuilder: .init(name: "M")"#, #"tableBuilder: .init(name: "T")"#)), name: "L"))))
		describe("Lobby.mock, menu M", Lobby.mock(name: "L", safeDIOverrides: .init(menuBuilder: .init(name: "M"))))
		"""# },
	)

	static let actorBuildsPlainBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Lobby: Instantiable {
			    public init(tableBuilder: Instantiator<Table>, name: String = "lobby") {
			        self.tableBuilder = tableBuilder
			        self.name = name
			    }
			    @Instantiated let tableBuilder: Instantiator<Table>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable {
			    public init(name: String = "menu") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable
			public actor Table: Instantiable {
			    public init(menuBuilder: Instantiator<Menu>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: Instantiator<Menu>
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Lamp: Instantiable {
			    public init(lampBuilder: Instantiator<Lamp>, tableBuilder: Instantiator<Table>, lobby: Lobby, name: String = "lamp") {
			        self.lampBuilder = lampBuilder
			        self.tableBuilder = tableBuilder
			        self.lobby = lobby
			        self.name = name
			    }
			    @Instantiated let lampBuilder: Instantiator<Lamp>
			    @Instantiated let tableBuilder: Instantiator<Table>
			    @Instantiated let lobby: Lobby
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Lamp.mock", Lamp.mock(), rounds: 2)
		describe("Lamp.mock, table T, its menu M", Lamp.mock(name: "L", safeDIOverrides: .init(tableBuilder: .init(menuBuilder: .init(name: "M"), name: "T"))), rounds: 2)
		"""# },
	)

	static let loopMemberBuiltTwoWays = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Lamp: Instantiable {
			    public init(lobbyBuilder: SendableInstantiator<Lobby>, menuMaker: Instantiator<Menu>, name: String = "lamp") {
			        self.lobbyBuilder = lobbyBuilder
			        self.menuMaker = menuMaker
			        self.name = name
			    }
			    @Received let lobbyBuilder: SendableInstantiator<Lobby>
			    @Instantiated let menuMaker: Instantiator<Menu>
			    let name: String
			}

			@Instantiable
			public final class Lobby: Instantiable {
			    public init(lampMaker: Instantiator<Lamp>, name: String = "lobby") {
			        self.lampMaker = lampMaker
			        self.name = name
			    }
			    @Instantiated let lampMaker: Instantiator<Lamp>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable {
			    public init(tableBuilder: SendableInstantiator<Table>, lobbyMaker: Instantiator<Lobby>, menuBuilder: SendableInstantiator<Menu>, name: String = "menu") {
			        self.tableBuilder = tableBuilder
			        self.lobbyMaker = lobbyMaker
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Received let tableBuilder: SendableInstantiator<Table>
			    @Instantiated let lobbyMaker: Instantiator<Lobby>
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    let name: String
			}

			@Instantiable
			public final class Table: Instantiable {
			    public init(menuBuilder: SendableInstantiator<Menu>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.name = name
			    }
			    @Received let menuBuilder: SendableInstantiator<Menu>
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Lamp.mock", Lamp.mock(), rounds: 3)
		describe("Lamp.mock, menu M", Lamp.mock(name: "L", safeDIOverrides: .init(menuMaker: .init(name: "M"))), rounds: 3)
		"""# },
	)

	static let libraryTypeReceivesBuilderOfItself = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Spotting: AnyObject, Sendable {}

			final class Spot: Spotting {
			    init(mark: String) { self.mark = mark }
			    let mark: String
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Detail: Instantiable {
			    public init(title: String, detailBuilder: ErasedInstantiator<String, Detail>, badge: Badge, spotting: (any Spotting)?, name: String = "detail") {
			        self.title = title
			        self.detailBuilder = detailBuilder
			        self.badge = badge
			        self.spotting = spotting
			        self.name = name
			    }
			    @Forwarded let title: String
			    @Received let detailBuilder: ErasedInstantiator<String, Detail>
			    @Instantiated let badge: Badge
			    @Instantiated(onlyIfAvailable: true) let spotting: (any Spotting)?
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(title: String, count: Int = 1) {
			        self.title = title
			        self.count = count
			    }
			    @Received let title: String
			    let count: Int
			}
			"""#),
		],
		program: { _ in #"""
		describe("Detail.mock", Detail.mock(title: "first"))
		describe("Detail.mock, name D, badge 5, spot S", Detail.mock(title: "first", name: "D", safeDIOverrides: .init(badge: .init(count: 5), spotting: Spot(mark: "S"))))
		"""# },
	)

	static let optionalReadAnsweredOnOneRouteOnly = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Cafe: Instantiable {
			    public init(lobby: Lobby, name: String = "cafe") {
			        self.lobby = lobby
			        self.name = name
			    }
			    @Instantiated let lobby: Lobby
			    let name: String
			}

			@Instantiable(generateDependencyTree: true)
			public final class Lobby: Instantiable {
			    public init(lateTable: LazilyInstantiated<Table>, lampBuilder: SendableInstantiator<Lamp>, name: String = "lobby") {
			        self.lateTable = lateTable
			        self.lampBuilder = lampBuilder
			        self.name = name
			    }
			    @Instantiated let lateTable: LazilyInstantiated<Table>
			    @Instantiated let lampBuilder: SendableInstantiator<Lamp>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable, Sendable {
			    public init(table: Table, name: String = "menu") {
			        self.table = table
			        self.name = name
			    }
			    @Instantiated let table: Table
			    let name: String
			}

			@Instantiable
			public final class Table: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, chairBuilder: SendableInstantiator<Chair>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.chairBuilder = chairBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    @Instantiated let chairBuilder: SendableInstantiator<Chair>
			    let name: String
			}

			@Instantiable
			public final class Chair: Instantiable, Sendable {
			    public init(table: Table?, name: String = "chair") {
			        self.table = table
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let table: Table?
			    let name: String
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    public init(shadeBuilder: Instantiator<Shade>, name: String = "lamp") {
			        self.shadeBuilder = shadeBuilder
			        self.name = name
			    }
			    @Instantiated let shadeBuilder: Instantiator<Shade>
			    let name: String
			}

			@Instantiable
			public final class Shade: Instantiable {
			    public init(clipBuilder: Instantiator<Clip>, name: String = "shade") {
			        self.clipBuilder = clipBuilder
			        self.name = name
			    }
			    @Instantiated let clipBuilder: Instantiator<Clip>
			    let name: String
			}

			@Instantiable
			public final class Clip: Instantiable {
			    public init(chair: Chair, name: String = "clip") {
			        self.chair = chair
			        self.name = name
			    }
			    @Instantiated let chair: Chair
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Cafe.mock", Cafe.mock(), rounds: 4)
		describe("Cafe.mock, table T, its chair C, lamp L", Cafe.mock(name: "R", safeDIOverrides: .init(lobby: .init(\#(order.arranged(#"lateTable: .init(chairBuilder: .init(name: "C"), name: "T")"#, #"lampBuilder: .init(name: "L")"#))))), rounds: 4)
		"""# },
	)

	/// `Chair` reads `table` only if available, on a route that builds `table` in another form, so nothing reads what
	/// `mock()` offers for it. `Lamp` reads `bulb` only if available, which nothing builds.
	static let optionalReadBesideValueNothingReads = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Cafe: Instantiable {
			    public init(lobby: Lobby, name: String = "cafe") {
			        self.lobby = lobby
			        self.name = name
			    }
			    @Instantiated let lobby: Lobby
			    let name: String
			}

			@Instantiable(generateDependencyTree: true)
			public final class Lobby: Instantiable {
			    public init(lateTable: LazilyInstantiated<Table>, lampBuilder: SendableInstantiator<Lamp>, name: String = "lobby") {
			        self.lateTable = lateTable
			        self.lampBuilder = lampBuilder
			        self.name = name
			    }
			    @Instantiated let lateTable: LazilyInstantiated<Table>
			    @Instantiated let lampBuilder: SendableInstantiator<Lamp>
			    let name: String
			}

			@Instantiable
			public final class Menu: Instantiable, Sendable {
			    public init(table: Table, name: String = "menu") {
			        self.table = table
			        self.name = name
			    }
			    @Instantiated let table: Table
			    let name: String
			}

			@Instantiable
			public final class Table: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>, chairBuilder: SendableInstantiator<Chair>, name: String = "table") {
			        self.menuBuilder = menuBuilder
			        self.chairBuilder = chairBuilder
			        self.name = name
			    }
			    @Instantiated let menuBuilder: SendableInstantiator<Menu>
			    @Instantiated let chairBuilder: SendableInstantiator<Chair>
			    let name: String
			}

			@Instantiable
			public final class Chair: Instantiable, Sendable {
			    public init(table: Table?, name: String = "chair") {
			        self.table = table
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let table: Table?
			    let name: String
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    public init(chair: Chair, bulb: Bulb?, name: String = "lamp") {
			        self.chair = chair
			        self.bulb = bulb
			        self.name = name
			    }
			    @Instantiated let chair: Chair
			    @Received(onlyIfAvailable: true) let bulb: Bulb?
			    let name: String
			}

			public struct Bulb: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Cafe.mock", Cafe.mock(), rounds: 2)
		describe("Cafe.mock, bulb B", Cafe.mock(bulb: Bulb("B")), rounds: 2)
		"""# },
	)

	static let publicLibraryMockPassedBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Panel: Instantiable {
			    public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, store: LazilyInstantiated<Store>, name: String = "panel") {
			        self.rowBuilder = rowBuilder
			        self.cellBuilder = cellBuilder
			        self.store = store
			        self.name = name
			    }
			    @Received let rowBuilder: Instantiator<Row>
			    @Received let cellBuilder: Instantiator<Cell>
			    @Instantiated let store: LazilyInstantiated<Store>
			    let name: String
			}

			@Instantiable
			public final class Store: Instantiable {
			    public init(rowBuilder: Instantiator<Row>, cellBuilder: Instantiator<Cell>, name: String = "store") {
			        self.rowBuilder = rowBuilder
			        self.cellBuilder = cellBuilder
			        self.name = name
			    }
			    @Instantiated let rowBuilder: Instantiator<Row>
			    @Instantiated let cellBuilder: Instantiator<Cell>
			    let name: String
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(cellBuilder: Instantiator<Cell>, name: String = "row") {
			        self.cellBuilder = cellBuilder
			        self.name = name
			    }
			    @Received let cellBuilder: Instantiator<Cell>
			    let name: String
			}

			@Instantiable
			public final class Cell: Instantiable {
			    public init(rowBuilder: Instantiator<Row>, name: String = "cell") {
			        self.rowBuilder = rowBuilder
			        self.name = name
			    }
			    @Received let rowBuilder: Instantiator<Row>
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		let passed = Instantiator<Row> { Row(cellBuilder: Instantiator { fatalError() }, name: "passed") }
		describe("Panel.mock", Panel.mock(), rounds: 3)
		print("panel's row:", Panel.mock(rowBuilder: passed).rowBuilder === passed ? "passed" : "own")
		print("cell's row:", Panel.mock(rowBuilder: passed).cellBuilder.instantiate().rowBuilder === passed ? "passed" : "own")
		print("store's row:", Panel.mock(rowBuilder: passed).store.instance.rowBuilder === passed ? "passed" : "own")
		print("store's cell's row:", Panel.mock(rowBuilder: passed).store.instance.cellBuilder.instantiate().rowBuilder === passed ? "passed" : "own")
		"""# },
	)

	static let bothPublic = Self(
		modules: [
			Module(name: "Cards", dependencies: [], types: #"""
			@Instantiable
			public final class Card: Instantiable {
			    public init(badge: Badge, name: String = "card") {
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Labels", dependencies: [], types: #"""
			@Instantiable
			public final class Label: Instantiable {
			    public init(badge: Badge, name: String = "label") {
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(text: String = "b") {
			        self.text = text
			    }
			    let text: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Cards", "Labels"], types: #"""
			import Cards
			import Labels

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(card: Card, label: Label) {
			        self.card = card
			        self.label = label
			    }
			    @Instantiated let card: Card
			    @Instantiated let label: Label
			}
			"""#),
		],
		program: { _ in #"""
		describe("Screen.mock", Screen.mock())
		"""# },
	)

	static let oneHiddenBuilt = Self(
		modules: [
			Module(name: "Cards", dependencies: [], types: #"""
			@Instantiable
			public final class Card: Instantiable {
			    init(badge: Badge, name: String = "card") {
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			final class Badge: Instantiable {
			    public init(count: Int = 1) {
			        self.count = count
			    }
			    let count: Int
			}
			"""#),
			Module(name: "Labels", dependencies: [], types: #"""
			@Instantiable
			public final class Label: Instantiable {
			    public init(badge: Badge, name: String = "label") {
			        self.badge = badge
			        self.name = name
			    }
			    @Instantiated let badge: Badge
			    let name: String
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(text: String = "b") {
			        self.text = text
			    }
			    let text: String
			}
			"""#),
			Module(name: "Mid", dependencies: ["Cards", "Labels"], types: #"""
			import Cards
			import Labels

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(card: Card, label: Label) {
			        self.card = card
			        self.label = label
			    }
			    @Instantiated let card: Card
			    @Instantiated let label: Label
			}
			"""#),
		],
		program: { _ in #"""
		describe("Screen.mock", Screen.mock())
		"""# },
	)

	static let placeNobodyFills = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Lamp: Sendable {}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(knob: Knob) {
			        self.knob = knob
			    }
			    @Instantiated let knob: Knob
			}

			@Instantiable
			public final class Knob: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Deck: Instantiable {
			    public init(lampBuilder: ErasedInstantiator<Void, any Lamp>, panelBuilder: SendableInstantiator<Panel>) {
			        self.lampBuilder = lampBuilder
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated(fulfilledByType: "TableLamp") let lampBuilder: ErasedInstantiator<Void, any Lamp>
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Tour: Instantiable {
			    public init(deck: Deck) {
			        self.deck = deck
			    }
			    @Instantiated let deck: Deck
			}

			@Instantiable(generateMock: true)
			public final class Fair: Instantiable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}
			"""#),
		],
		program: { _ in #"""
		final class Torch: Lamp {}
		let knob = Knob()
		describe("Tour.mock", Tour.mock(lampBuilder: ErasedInstantiator { Torch() }), rounds: 2)
		describe("Tour.mock, panel's knob passed", (knob: knob, mock: Tour.mock(lampBuilder: ErasedInstantiator { Torch() }, safeDIOverrides: .init(deck: .init(panelBuilder: .init(knob: { knob }))))), rounds: 2)
		describe("Fair.mock, panel's knob passed", (knob: knob, mock: Fair.mock(safeDIOverrides: .init(panelBuilder: .init(knob: { knob })))), rounds: 2)
		"""# },
	)

	static let publicMockCall = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(knob: Knob) {
			        self.knob = knob
			    }
			    @Instantiated let knob: Knob
			}

			@Instantiable
			public final class Knob: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Deck: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}
			"""#),
			Module(name: "Mid", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: true)
			public final class Tour: Instantiable {
			    public init(deck: Deck) {
			        self.deck = deck
			    }
			    @Instantiated let deck: Deck
			}

			@Instantiable(generateMock: true)
			public final class Fair: Instantiable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}
			"""#),
		],
		program: { _ in #"""
		let knob = Knob()
		describe("Tour.mock", Tour.mock(), rounds: 2)
		describe("Tour.mock, panel's knob passed", (knob: knob, mock: Tour.mock(safeDIOverrides: .init(deck: .init(panelBuilder: .init(knob: { knob }))))), rounds: 2)
		describe("Fair.mock, panel's knob passed", (knob: knob, mock: Fair.mock(safeDIOverrides: .init(panelBuilder: .init(knob: { knob })))), rounds: 2)
		"""# },
	)

	static let libraryRootTakesBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Light: AnyObject, Sendable {}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Deck: Instantiable {
			    public init(light: any Light) {
			        self.light = light
			    }
			    @Instantiated(fulfilledByType: "Beacon") let light: any Light
			}

			@Instantiable(generateMock: true)
			public final class Bridge: Instantiable {
			    public init(deck: Deck) {
			        self.deck = deck
			    }
			    @Instantiated let deck: Deck
			}

			@Instantiable(generateMock: true)
			public final class Fair: Instantiable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			}

			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(knob: Knob) {
			        self.knob = knob
			    }
			    @Instantiated let knob: Knob
			}

			@Instantiable
			public final class Knob: Instantiable, Sendable {
			    public init() {}
			}
			"""#),
		],
		program: { _ in #"""
		final class Lamp: Light {}
		let lamp = Lamp()
		describe("Deck.mock, lamp from the builder", (lamp: lamp, mock: Deck.mock(beacon_LightBuilder: { lamp })))
		describe("Bridge.mock, lamp passed", (lamp: lamp, mock: Bridge.mock(light: lamp)))
		describe("Fair.mock", Fair.mock(), rounds: 2)
		"""# },
	)
}
