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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s `actor` whose open place the app fills with an object that
/// reads a value which the library makes lazily, the shape of a fault where the app’s code asked Swift whether the lazy wrapper,
/// which is never `Sendable`, may be shared with the `actor`, so that Swift 6 refused the app.
///
/// `Page`, a library type, makes `Panel` through a builder. `Panel` holds a lazy `Ledger` and, through a `Shelf` and the library type
/// `Frame`, the actor `Sheet`. `Sheet`, or a `Tile` that it holds, has a place for a `Badge`, which the app’s `Pin` fills, and the
/// `Pin` or what it builds reads the ledger. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’
/// graphs into one batch.
///
/// What each probe reads: that the ledger beneath the `actor` is the one of the `Panel` that holds it, for two panels, and that
/// each panel has a ledger of its own.
///
/// The axes of the shape matrix the draw draws:
/// - What of the `Pin` reads the ledger (the `Pin`, under its label or another or as the wrapper, a child, a grandchild, a child in a
///   builder, a lazy child): drawn (`Reader`).
/// - Where the place stands (in the `actor`, in a type that it holds by value or behind a builder): drawn (`Place`).
/// - The ledger’s wrapper: a plain one or a `SendableLazilyInstantiated`, drawn (`wrapperIsSendable`).
/// - Whether the place is open only if available: drawn (`placeIsOptional`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
///
/// Cells not drawn, each with its reason:
/// - A `Ledger` that isn’t `Sendable`, or that a superclass or a protocol may put on a global actor: Swift refuses it, as
///   `SafeDIToolSeamLazyValueSharedWithActorTests` checks.
/// - An `actor` of the app: `GraphFuzzerLazyValueForActorDraw` draws it.
/// - A mock: it builds the library’s types itself, in one function.
/// - The SwiftPM plugin’s way of running the tool: both write the same app code for a graph without a root beside a library type.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLazyValueSharedWithActorDraw {
	/// "LazyShar" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C617A7953686172

	/// What of the `Pin` reads the ledger.
	enum Reader: CaseIterable, Equatable {
		case pin
		/// The `Pin`, under a name of its own.
		case renamed
		case child
		case grandchild
		case childInBuilder
		case lazyChild
		/// The `Pin`, which takes the wrapper.
		case wrapper

		/// Whether the `actor` keeps something that reads the ledger later.
		var readsLater: Bool {
			switch self {
			case .pin, .renamed, .child, .grandchild: false
			case .childInBuilder, .lazyChild, .wrapper: true
			}
		}
	}

	/// Where the place stands that the `Pin` fills.
	enum Place: CaseIterable, Equatable {
		case ofActor
		/// The place of `Tile`, which the `actor` holds.
		case ofTile
		/// The place of `Tile`, which the `actor` makes through a builder.
		case ofTileInBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let reader: Reader
		let place: Place
		let wrapperIsSendable: Bool
		let placeIsOptional: Bool
		let isReversed: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether Swift refused the graph while its app’s code asked about the wrapper.
		var hasShapeOfFault: Bool {
			!wrapperIsSendable
		}

		/// Whether the `actor` keeps something that reads the ledger later, so that it has to keep what creates the ledger.
		var actorKeepsWhatCreatesTheLedger: Bool {
			place == .ofTileInBuilder || reader.readsLater
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let reader = random.element(of: Reader.allCases)
		let place = random.percentChance(75) ? random.element(of: [Place.ofActor, .ofTile]) : .ofTileInBuilder
		return Draw(
			seed: seed,
			reader: reader,
			place: place,
			wrapperIsSendable: random.percentChance(25),
			placeIsOptional: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy value shared with actor seed \(draw.seed)", modules: modules(of: draw), integration: .moduleInfo, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Frames`, `Pages` above it, and `App` above both, in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", kind: String = "public final class", conformances: String = "", _ members: [(attribute: String, label: String, type: String)] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(attribute)
			\(kind) \(prefix)\(name): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func built(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			("@Instantiated", label, type)
		}
		let badge = draw.placeIsOptional
			? (attribute: "@Instantiated(onlyIfAvailable: true)", label: "badge", type: "(any \(prefix)Badge)?")
			: built("badge", "any \(prefix)Badge")
		let heldByActor = switch draw.place {
		case .ofActor: badge
		case .ofTile: built("tile", "\(prefix)Tile")
		case .ofTileInBuilder: built("tileBuilder", "Instantiator<\(prefix)Tile>")
		}
		let ledger = (attribute: "@Received", label: "ledger", type: "\(prefix)Ledger")
		let wrapper = "\(draw.wrapperIsSendable ? "Sendable" : "")LazilyInstantiated<\(prefix)Ledger>"
		let child = type("Child", [ledger])
		let ofPin: (member: (attribute: String, label: String, type: String), types: [String]) = switch draw.reader {
		case .pin: (ledger, [])
		case .renamed: (("@Received(fulfilledByDependencyNamed: \"ledger\", ofType: \(prefix)Ledger.self)", "book", "\(prefix)Ledger"), [])
		case .child: (built("child", "\(prefix)Child"), [child])
		case .grandchild: (built("parent", "\(prefix)Parent"), [type("Parent", [built("child", "\(prefix)Child")]), child])
		case .childInBuilder: (built("childBuilder", "Instantiator<\(prefix)Child>"), [child])
		case .lazyChild: (built("child", "LazilyInstantiated<\(prefix)Child>"), [child])
		case .wrapper: (("@Received", "ledger", wrapper), [])
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let frames = [
			"import SafeDI\n",
			"public protocol \(prefix)Content: AnyObject, Sendable {}\n",
			type("Frame", attribute: library, [built("content", "any \(prefix)Content")]),
		]
		let pages = [
			"import Frames\nimport SafeDI\n",
			"public protocol \(prefix)Badge: AnyObject {}\n",
			type("Ledger", conformances: ", Sendable"),
			type("Panel", [built("shelf", "\(prefix)Shelf"), built("ledger", wrapper)]),
			type("Shelf", [built("frame", "\(prefix)Frame")]),
			type("Page", attribute: library, [built("panelBuilder", "Instantiator<\(prefix)Panel>")]),
			type("Sheet", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Content).self])", kind: "public actor", conformances: ", \(prefix)Content", [heldByActor]),
		] + (draw.place == .ofActor ? [] : [type("Tile", [badge])])
		let app = [
			"import Frames\nimport Pages\nimport SafeDI\n",
			type("Pin", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", conformances: ", \(prefix)Badge", [ofPin.member]),
		] + ofPin.types + [
			type("Root", attribute: "@Instantiable(isRoot: true)", [built("page", "\(prefix)Page")]),
		]
		return [
			ModuleFixture(name: "Frames", packageName: "shop", swiftFileContentByFilePath: ["Frames.swift": frames.joined(separator: "\n")]),
			ModuleFixture(name: "Pages", packageName: "shop", swiftFileContentByFilePath: ["Pages.swift": pages.joined(separator: "\n")], dependencies: ["Frames"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Frames", "Pages"]),
		]
	}

	/// The probe of `draw`’s graph. A `Mirror` reads what the `actor` holds, which Swift lets no code outside of it name.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let tile = switch draw.place {
		case .ofActor: "sheet"
		case .ofTile: "held(\"tile\", by: sheet)"
		case .ofTileInBuilder: "(held(\"tileBuilder\", by: sheet) as! Instantiator<\(prefix)Tile>).instantiate()"
		}
		let ledger = switch draw.reader {
		case .pin: "pin.ledger"
		case .renamed: "pin.book"
		case .child: "pin.child.ledger"
		case .grandchild: "pin.parent.child.ledger"
		case .childInBuilder: "pin.childBuilder.instantiate().ledger"
		case .lazyChild: "pin.child.instance.ledger"
		case .wrapper: "pin.ledger.instance"
		}
		let statements = [
			"func held(_ label: String, by object: Any) -> Any { Mirror(reflecting: object).children.first { $0.label == label }!.value }",
			"func ledger(beneath panel: \(prefix)Panel) -> \(prefix)Ledger? { let sheet = panel.shelf.frame.content; guard let pin = held(\"badge\", by: \(tile)) as? \(prefix)Pin else { return nil }; return \(ledger) }",
			"let page = \(prefix)Root().page",
			"let panels = [page.panelBuilder.instantiate(), page.panelBuilder.instantiate()]",
			"let ledgers = panels.map { panel in ledger(beneath: panel).map { $0 === panel.ledger.instance ? \"its panel’s\" : \"another\" } ?? \"none\" }",
			"return (ledgers + [panels[0].ledger.instance === panels[1].ledger.instance ? \"shared\" : \"apart\"]).joined(separator: \", \")",
		]
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "ledgers",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "its panel’s, its panel’s, apart",
			),
		]
	}
}
