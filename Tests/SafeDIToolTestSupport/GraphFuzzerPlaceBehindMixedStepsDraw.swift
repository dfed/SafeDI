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

/// The small apps in which a library's screens open each other in a loop with one `Sendable` step, and a place on the last
/// screen reads a value that the first one makes. They are listed cell by cell rather than drawn by seed.
///
/// `Browse`'s `Feed` makes a `Draft` and opens `Post` and `Author`; `Author` and `Search` both open `Topic`, `Topic` opens
/// `Saved`, and `Search` opens `Feed` again through a `SendableInstantiator`. `Saved` has the place `badge`, which `App`'s
/// `Badge` fills and which reads the draft. The one `Sendable` step puts plain screens inside a `@Sendable` function too, and
/// there the code once handed the place none of what the screens around it receive, so SafeDI stopped the app with an error.
///
/// What the screens between `Feed` and `Saved` do with the draft decides which function hands it on, so each cell says whether
/// `Author`, `Topic`, `Search` and `Saved` leave it out, require it or receive it only if available.
///
/// In the cells of `DraftMaker.root` the app's `Root` makes the draft, `Feed` leaves it out, and `Banner`, which opens
/// nothing and stands beside the way to `Badge`, makes a draft of its own. `Badge` requires the draft, which no screen does.
///
/// In the cells of the second shape (`Shape.shelves`) the loop leads through two libraries. `Browse`'s `Shelf` makes the draft
/// and has the place `stand`, which `Reading`'s `Stand` fills. `Stand` has the place `badge` and opens `Browse`'s `Catalog`
/// through a `SendableInstantiator`, which opens a `Shelf` again. `Stand` may receive the draft only if available where the
/// `Badge` beneath it requires it, since every `Shelf` around a `Stand` makes one.
///
/// The probe walks two rounds along both ways from `Feed` to `Saved`, or three rounds of shelves, and reads whether each
/// `Badge` holds the draft of the `Feed` or `Shelf` it was opened from, or the app's. SafeDI 2.4.6 reads the same in every cell.
///
/// Every type's name starts with `M<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A `Badge` that requires the draft where no screen between `Feed` and `Saved` requires it and `Feed` makes it: SafeDI refuses it, as
///   2.4.6 does.
/// - A `Stand` that also opens a `Shelf` by itself (`standOpensShelf`) where the `Catalog`'s builder is a plain one, where
///   `Stand` leaves the draft out, or where it receives it only if available and `Badge` requires it: SafeDI refuses each, as
///   2.4.6 does.
/// - A renamed, forwarded or erased draft: it changes how the draft is spelled, not which function hands it on.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceBehindMixedStepsDraw {
	/// What a type does with the draft.
	enum Receipt: CaseIterable, Equatable {
		case none
		case required
		case onlyIfAvailable
	}

	/// The screen that opens `Banner`.
	enum BannerOpener: CaseIterable, Equatable {
		case search
		case topic
	}

	/// The type that makes the draft that `Badge` holds.
	enum DraftMaker: Equatable {
		case feed
		case root(besideBannerOpenedBy: BannerOpener)
	}

	/// Which loop a cell has, and what its types do with the draft.
	enum Shape: Equatable {
		case screens(author: Receipt, topic: Receipt, search: Receipt, saved: Receipt, maker: DraftMaker)
		case shelves(stand: Receipt, catalogOpensShelfInSendableFunction: Bool, standOpensShelf: Bool)
	}

	struct Cell: Equatable {
		let number: Int
		let shape: Shape
		let badge: Receipt
		/// Whether every type declares its properties in the opposite order.
		let isReversed: Bool
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"M\(number)_"
		}
	}

	/// Every mix of receipts that SafeDI accepts. The order of the properties and the integration change from cell to cell, and
	/// each mix of the second shape stands in both orders.
	static let cells: [Cell] = (screens + shelves + screensBesideBanner).enumerated().map { number, cell in
		Cell(number: number, shape: cell.shape, badge: cell.badge, isReversed: cell.isReversed, integration: cell.integration)
	}

	private typealias CellBeforeNumbering = (shape: Shape, badge: Receipt, isReversed: Bool, integration: MultiModuleIntegration)

	private static let receipts: [Receipt] = [.required, .onlyIfAvailable]

	private static let receiptsButRequired: [Receipt] = [.none, .onlyIfAvailable]

	private static let screens: [CellBeforeNumbering] = Receipt.allCases.flatMap { author in
		Receipt.allCases.flatMap { topic in
			Receipt.allCases.flatMap { search in
				receipts.flatMap { saved in
					receipts.map { badge in (receiptsOnTheWay: (author, topic, search, saved), badge: badge) }
				}
			}
		}
	}
	.enumerated()
	.compactMap { number, cell in
		let (author, topic, search, saved) = cell.receiptsOnTheWay
		guard cell.badge == .onlyIfAvailable || [author, topic, search, saved].contains(.required) else { return nil }
		return (
			shape: .screens(author: author, topic: topic, search: search, saved: saved, maker: .feed),
			badge: cell.badge,
			isReversed: (number + number / 4) & 1 == 1,
			integration: (number / 2 + number / 12) & 1 == 1 ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	private static let screensBesideBanner: [CellBeforeNumbering] = BannerOpener.allCases.flatMap { opener in
		receiptsButRequired.flatMap { author in
			receiptsButRequired.flatMap { topic in
				receiptsButRequired.map { search in
					Shape.screens(author: author, topic: topic, search: search, saved: .onlyIfAvailable, maker: .root(besideBannerOpenedBy: opener))
				}
			}
		}
	}
	.enumerated()
	.map { number, shape in
		(shape: shape, badge: .required, isReversed: (number + number / 4) & 1 == 1, integration: (number / 2 + number / 8) & 1 == 1 ? .moduleInfo : .swiftPackagePlugin)
	}

	private static let shelves: [CellBeforeNumbering] = Receipt.allCases.flatMap { stand in
		receipts.flatMap { badge in
			[(false, false), (true, false), (true, true)].filter { _, standOpensShelf in
				!standOpensShelf || stand == .required || (stand == .onlyIfAvailable && badge == .onlyIfAvailable)
			}
			.map { catalogOpensShelfInSendableFunction, standOpensShelf in
				(shape: Shape.shelves(stand: stand, catalogOpensShelfInSendableFunction: catalogOpensShelfInSendableFunction, standOpensShelf: standOpensShelf), badge: badge)
			}
		}
	}
	.enumerated()
	.flatMap { number, cell in
		[false, true].map { isReversed in
			(shape: cell.shape, badge: cell.badge, isReversed: isReversed, integration: (number & 1 == 1) == isReversed ? .moduleInfo : .swiftPackagePlugin)
		}
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		typealias Property = (declaration: String, label: String, type: String)
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", _ properties: [Property] = []) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, \(conformance)@unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func opens(_ name: String, wrapper: String = "Instantiator") -> Property {
			("@Instantiated", "\(name.lowercased())Builder", "\(wrapper)<\(prefix)\(name)>")
		}
		func draft(_ receipt: Receipt) -> [Property] {
			switch receipt {
			case .none: []
			case .required: [("@Received", "draft", "\(prefix)Draft")]
			case .onlyIfAvailable: [("@Received(onlyIfAvailable: true)", "draft", "\(prefix)Draft?")]
			}
		}
		let root = "@Instantiable(generateDependencyTree: true)"
		let badge = type("Badge", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badging).self])", conformance: "\(prefix)Badging, ", draft(cell.badge))
		let madeDraft: Property = ("@Instantiated", "draft", "\(prefix)Draft")
		func app(holding library: String, making properties: [Property] = []) -> String {
			badge + "\n" + type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", library.lowercased(), "\(prefix)\(library)")] + properties)
		}
		func module(_ name: String, _ declarations: [String], dependencies: [String] = []) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "\(name.lowercased())pkg", swiftFileContentByFilePath: ["\(name).swift": (dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n" + declarations.joined(separator: "\n")], dependencies: dependencies)
		}
		let badging = "public protocol \(prefix)Badging: AnyObject, Sendable {}\n"
		let badgePlace: Property = ("@Instantiated", "badge", "any \(prefix)Badging")
		switch cell.shape {
		case let .screens(author, topic, search, saved, maker):
			let (feedMakes, rootMakes, bannerOpener): ([Property], [Property], BannerOpener?) = switch maker {
			case .feed: ([madeDraft], [], nil)
			case let .root(opener): ([], [madeDraft], opener)
			}
			func banner(openedBy opener: BannerOpener) -> [Property] {
				opener == bannerOpener ? [opens("Banner")] : []
			}
			return [
				module("Browse", [
					badging,
					type("Draft"),
					type("Feed", [opens("Post"), opens("Author")] + feedMakes),
					type("Post", [opens("Search")]),
					type("Author", [opens("Search"), opens("Topic")] + draft(author)),
					type("Search", [opens("Topic"), opens("Feed", wrapper: "SendableInstantiator")] + draft(search) + banner(openedBy: .search)),
					type("Topic", [opens("Saved")] + draft(topic) + banner(openedBy: .topic)),
					type("Saved", [opens("Author")] + draft(saved) + [badgePlace]),
					type("Home", attribute: root, [opens("Feed")]),
				] + (bannerOpener == nil ? [] : [type("Banner", [madeDraft])])),
				module("App", [app(holding: "Home", making: rootMakes)], dependencies: ["Browse"]),
			]
		case let .shelves(stand, catalogOpensShelfInSendableFunction, standOpensShelf):
			return [
				module("Browse", [
					"public protocol \(prefix)Standing: AnyObject, Sendable {}\n",
					badging,
					type("Draft"),
					type("Shelf", [("@Instantiated", "stand", "any \(prefix)Standing"), madeDraft]),
					type("Catalog", attribute: root, [opens("Shelf", wrapper: catalogOpensShelfInSendableFunction ? "SendableInstantiator" : "Instantiator")]),
				]),
				module("Reading", [
					type(
						"Stand",
						attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Standing).self])",
						conformance: "\(prefix)Standing, ",
						draft(stand) + [opens("Catalog", wrapper: "SendableInstantiator")] + (standOpensShelf ? [opens("Shelf")] : []) + [badgePlace],
					),
					type("Room", attribute: root, [opens("Shelf")]),
				], dependencies: ["Browse"]),
				module("App", [app(holding: "Room")], dependencies: ["Browse", "Reading"]),
			]
		}
	}

	/// The probe of `cell`'s graph.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let statements: [String]
		let readCount: Int
		switch cell.shape {
		case let .screens(_, _, _, _, maker):
			let draft = switch maker {
			case .feed: "feed.draft"
			case .root: "root.draft"
			}
			statements = [
				"let root = \(prefix)Root()",
				"var feed = root.home.feedBuilder.instantiate()",
				"var reads = [Bool]()",
				"func read(_ topic: \(prefix)Topic, _ feed: \(prefix)Feed) -> \(prefix)Saved { let saved = topic.savedBuilder.instantiate(); reads.append((saved.badge as? \(prefix)Badge)?.draft === \(draft)); return saved }",
				"for _ in 0..<2 { let author = feed.authorBuilder.instantiate(); let search = feed.postBuilder.instantiate().searchBuilder.instantiate(); _ = read(search.topicBuilder.instantiate(), feed); let again = read(author.topicBuilder.instantiate(), feed).authorBuilder.instantiate(); _ = read(again.topicBuilder.instantiate(), feed); let next = again.searchBuilder.instantiate(); _ = read(next.topicBuilder.instantiate(), feed); feed = next.feedBuilder.instantiate() }",
			]
			readCount = 8
		case let .shelves(_, _, standOpensShelf):
			statements = [
				"var shelf = \(prefix)Root().room.shelfBuilder.instantiate()",
				"var reads = [Bool]()",
				"func read(_ shelf: \(prefix)Shelf) -> \(prefix)Stand? { let stand = shelf.stand as? \(prefix)Stand; reads.append(stand.flatMap { $0.badge as? \(prefix)Badge }.map { $0.draft === shelf.draft } ?? false); return stand }",
				"for _ in 0..<3 { guard let stand = read(shelf) else { break }; \(standOpensShelf ? "_ = read(stand.shelfBuilder.instantiate()); " : "")shelf = stand.catalogBuilder.instantiate().shelfBuilder.instantiate() }",
			]
			readCount = standOpensShelf ? 6 : 3
		}
		return [
			.init(
				name: "badges",
				expression: "{ () -> String in \((statements + ["return \"\\(reads)\""]).joined(separator: "; ")) }()",
				expected: "\([Bool](repeating: true, count: readCount))",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place behind mixed steps, cell \(cell.number)", modules: modules(of: cell), integration: cell.integration, probePaths: probePaths(of: cell))
	}
}
